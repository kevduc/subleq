import {
  DEFAULT_MEM_SIZE,
  DISPLAY_HEIGHT,
  DISPLAY_WIDTH,
  computeMemoryMap,
  formatBytes,
  SOUND_CHANNELS,
  soundRegAddr,
} from './memoryMap';

export interface AssemblerDiagnostic {
  line: number; // 1-based
  column: number; // 1-based
  message: string;
}

export interface AssembleResult {
  ok: boolean;
  words: Int32Array;
  errors: AssemblerDiagnostic[];
  warnings: AssemblerDiagnostic[];
  /** Maps emitted word address -> 1-based source line (or 0 if padded via .org/.fill). */
  addressToLine: Int32Array;
  /** Maps 1-based source line -> first word address emitted on that line. */
  lineToAddress: Map<number, number>;
  /** Symbol table (constants + labels). */
  symbols: Map<string, number>;
  /** Maps word address -> label names declared at that address. */
  addressToLabels: Map<number, string[]>;
}

interface UnresolvedWord {
  expr: string;
  line: number;
  column: number;
  hereAddr: number;
}

const IDENT_RE = /^[A-Za-z_.$?][A-Za-z0-9_.$?]*$/;
export const LEADING_LABEL_RE = /^(\s*)([A-Za-z_.][A-Za-z0-9_.]*)\s*:/;
export const CONSTANT_DECLARATION_RE = /^\s*([A-Za-z_.][A-Za-z0-9_.]*)\s*(?:=\s*|\s+)([\s\S]+)$/;

function stripComment(rawLine: string): string {
  const semi = rawLine.indexOf(';');
  const hash = rawLine.indexOf('#');
  const slash = rawLine.indexOf('//');
  let cut = rawLine.length;
  if (semi !== -1 && semi < cut) cut = semi;
  if (hash !== -1 && hash < cut) cut = hash;
  if (slash !== -1 && slash < cut) cut = slash;
  return rawLine.slice(0, cut);
}

/**
 * Splits a statement tail into operand expression strings.
 * - If commas are present, splits on commas.
 * - Otherwise splits on whitespace, while merging standalone binary `+`, `-`, `*` operators
 *   with adjacent operands (so `a -1 c` is 3 operands `[a, -1, c]`, while `VRAM + 32` is 1 operand).
 */
function splitOperands(text: string): Array<{ expr: string; offset: number }> {
  const trimmed = text.trim();
  if (!trimmed) return [];

  if (text.includes(',')) {
    const parts: Array<{ expr: string; offset: number }> = [];
    let start = 0;
    for (let i = 0; i <= text.length; i++) {
      if (i === text.length || text[i] === ',') {
        const seg = text.slice(start, i);
        const lead = seg.length - seg.trimStart().length;
        parts.push({ expr: seg.trim(), offset: start + lead });
        start = i + 1;
      }
    }
    return parts;
  }

  // Space-separated mode
  const rawTokens: Array<{ tok: string; offset: number }> = [];
  const re = /\S+/g;
  let match: RegExpExecArray | null;
  while ((match = re.exec(text)) !== null) {
    rawTokens.push({ tok: match[0], offset: match.index });
  }

  const merged: Array<{ expr: string; offset: number }> = [];
  let i = 0;
  while (i < rawTokens.length) {
    let expr = rawTokens[i].tok;
    const offset = rawTokens[i].offset;
    i += 1;
    while (i < rawTokens.length) {
      const nextTok = rawTokens[i].tok;
      // If current expr ends with binary op, join next token
      if (/[+*]$/.test(expr) || (expr.endsWith('-') && expr.length > 1)) {
        expr += nextTok;
        i += 1;
        continue;
      }
      // If next token is standalone binary `+`, `-`, or `*`, join operator + following token
      if ((nextTok === '+' || nextTok === '-' || nextTok === '*') && i + 1 < rawTokens.length) {
        expr += nextTok + rawTokens[i + 1].tok;
        i += 2;
        continue;
      }
      // If next token starts with `+` or `*` (e.g. `VRAM +32`), join
      if ((nextTok.startsWith('+') || nextTok.startsWith('*')) && nextTok.length > 1) {
        expr += nextTok;
        i += 1;
        continue;
      }
      break;
    }
    merged.push({ expr, offset });
  }
  return merged;
}

type ExprToken =
  | { type: 'num'; value: number }
  | { type: 'ident'; name: string }
  | { type: 'op'; op: '+' | '-' | '*' | '(' | ')' };

function tokenizeExpr(expr: string): ExprToken[] {
  const tokens: ExprToken[] = [];
  let i = 0;
  while (i < expr.length) {
    const ch = expr[i];
    if (/\s/.test(ch)) {
      i += 1;
      continue;
    }
    if (ch === '+' || ch === '-' || ch === '*' || ch === '(' || ch === ')') {
      tokens.push({ type: 'op', op: ch });
      i += 1;
      continue;
    }
    if (/[0-9]/.test(ch)) {
      let start = i;
      if (ch === '0' && (expr[i + 1] === 'x' || expr[i + 1] === 'X')) {
        i += 2;
        while (i < expr.length && /[0-9a-fA-F_]/.test(expr[i])) i += 1;
        const rawHex = expr.slice(start + 2, i).replace(/_/g, '');
        if (!rawHex) throw new Error(`Invalid hex literal in "${expr}"`);
        tokens.push({ type: 'num', value: parseInt(rawHex, 16) | 0 });
      } else if (ch === '0' && (expr[i + 1] === 'b' || expr[i + 1] === 'B')) {
        i += 2;
        while (i < expr.length && /[01_]/.test(expr[i])) i += 1;
        const rawBin = expr.slice(start + 2, i).replace(/_/g, '');
        if (!rawBin) throw new Error(`Invalid binary literal in "${expr}"`);
        tokens.push({ type: 'num', value: parseInt(rawBin, 2) | 0 });
      } else {
        while (i < expr.length && /[0-9_]/.test(expr[i])) i += 1;
        if (i < expr.length && /[A-Za-z]/.test(expr[i])) {
          throw new Error(`Invalid number literal "${expr.slice(start, i + 1)}"`);
        }
        const rawDec = expr.slice(start, i).replace(/_/g, '');
        tokens.push({ type: 'num', value: parseInt(rawDec, 10) | 0 });
      }
      continue;
    }
    if (/[A-Za-z_.$?]/.test(ch)) {
      const start = i;
      if (ch === '?' || ch === '$') {
        i += 1;
        tokens.push({ type: 'ident', name: ch });
        continue;
      }
      while (i < expr.length && /[A-Za-z0-9_.]/.test(expr[i])) i += 1;
      tokens.push({ type: 'ident', name: expr.slice(start, i) });
      continue;
    }
    throw new Error(`Unexpected character '${ch}' in expression "${expr}"`);
  }
  return tokens;
}

function evaluateExpr(
  expr: string,
  symbols: Map<string, number>,
  hereAddr: number
): number {
  const tokens = tokenizeExpr(expr);
  if (tokens.length === 0) {
    throw new Error('Empty operand expression');
  }
  let pos = 0;

  function parseAddSub(): number {
    let left = parseMul();
    while (pos < tokens.length) {
      const tok = tokens[pos];
      if (tok.type === 'op' && (tok.op === '+' || tok.op === '-')) {
        pos += 1;
        const right = parseMul();
        left = tok.op === '+' ? (left + right) | 0 : (left - right) | 0;
      } else {
        break;
      }
    }
    return left;
  }

  function parseMul(): number {
    let left = parseUnary();
    while (pos < tokens.length) {
      const tok = tokens[pos];
      if (tok.type === 'op' && tok.op === '*') {
        pos += 1;
        const right = parseUnary();
        left = Math.imul(left, right);
      } else {
        break;
      }
    }
    return left;
  }

  function parseUnary(): number {
    const tok = tokens[pos];
    if (!tok) throw new Error(`Incomplete expression "${expr}"`);
    if (tok.type === 'op' && tok.op === '+') {
      pos += 1;
      return parseUnary();
    }
    if (tok.type === 'op' && tok.op === '-') {
      pos += 1;
      return (-parseUnary()) | 0;
    }
    if (tok.type === 'op' && tok.op === '(') {
      pos += 1;
      const inner = parseAddSub();
      const close = tokens[pos];
      if (!close || close.type !== 'op' || close.op !== ')') {
        throw new Error(`Missing closing ')' in "${expr}"`);
      }
      pos += 1;
      return inner;
    }
    if (tok.type === 'num') {
      pos += 1;
      return tok.value;
    }
    if (tok.type === 'ident') {
      pos += 1;
      if (tok.name === '?' || tok.name === '$') {
        return hereAddr;
      }
      const val = symbols.get(tok.name);
      if (val === undefined) {
        throw new Error(`Undefined label or constant '${tok.name}'`);
      }
      return val;
    }
    throw new Error(`Unexpected token in "${expr}"`);
  }

  const result = parseAddSub();
  if (pos < tokens.length) {
    throw new Error(`Unexpected trailing tokens in expression "${expr}"`);
  }
  return result | 0;
}

export function createBuiltinSymbols(memSize: number = DEFAULT_MEM_SIZE): Map<string, number> {
  const layout = computeMemoryMap(memSize);
  const soundSymbols: Array<[string, number]> = [];
  for (let ch = 0; ch < SOUND_CHANNELS; ch++) {
    for (const reg of ['NOTE', 'VOL', 'LEN'] as const) {
      soundSymbols.push([`SND${ch}_${reg}`, soundRegAddr(layout, ch, reg)]);
    }
  }
  return new Map<string, number>([
    ...soundSymbols,
    ['MEM_SIZE', layout.memSize],
    ['RAM_END', layout.programEnd],
    ['PROGRAM_CAPACITY', layout.programCapacity],
    ['MMIO_BASE', layout.mmioBase],
    ['IN_LEFT', layout.inLeftAddr],
    ['IN_RIGHT', layout.inRightAddr],
    ['IN_ACTION', layout.inActionAddr],
    ['IN_RANDOM', layout.inRandomAddr],
    ['IN_UP', layout.inUpAddr],
    ['IN_DOWN', layout.inDownAddr],
    ['SYNC_VBLANK', layout.syncVblankAddr],
    ['VRAM', layout.vramBase],
    ['VRAM_END', layout.vramEnd],
    ['DISPLAY_W', DISPLAY_WIDTH],
    ['DISPLAY_H', DISPLAY_HEIGHT],
    ['HALT', -1],
  ]);
}

export function assemble(source: string, memSize: number = DEFAULT_MEM_SIZE): AssembleResult {
  const layout = computeMemoryMap(memSize);
  const symbols = createBuiltinSymbols(memSize);
  const builtinNames = new Set(symbols.keys());

  const errors: AssemblerDiagnostic[] = [];
  const warnings: AssemblerDiagnostic[] = [];
  const unresolved: Array<UnresolvedWord | { value: number; line: number }> = [];
  const lineToAddress = new Map<number, number>();
  const addressToLabels = new Map<number, string[]>();

  const lines = source.split(/\r?\n/);

  for (let idx = 0; idx < lines.length; idx++) {
    const lineNum = idx + 1;
    const rawLine = lines[idx];
    const clean = stripComment(rawLine);
    if (!clean.trim()) continue;

    let cursor = 0;
    // Extract any leading labels (`foo: bar: ...`)
    while (cursor < clean.length) {
      const rest = clean.slice(cursor);
      const labelMatch = rest.match(LEADING_LABEL_RE);
      if (!labelMatch) break;

      const labelName = labelMatch[2];
      const col = cursor + labelMatch[1].length + 1;
      if (builtinNames.has(labelName)) {
        errors.push({
          line: lineNum,
          column: col,
          message: `Cannot redefine built-in hardware symbol '${labelName}'.`,
        });
      } else if (symbols.has(labelName)) {
        errors.push({
          line: lineNum,
          column: col,
          message: `Duplicate label or constant '${labelName}'.`,
        });
      } else {
        const addr = unresolved.length;
        symbols.set(labelName, addr);
        const list = addressToLabels.get(addr) ?? [];
        list.push(labelName);
        addressToLabels.set(addr, list);
      }
      cursor += labelMatch[0].length;
    }

    const body = clean.slice(cursor);
    const trimmedBody = body.trim();
    if (!trimmedBody) continue;

    const bodyLead = cursor + (body.length - body.trimStart().length);
    const firstWordMatch = trimmedBody.match(/^(\S+)([\s\S]*)$/);
    if (!firstWordMatch) continue;

    const head = firstWordMatch[1];
    const tail = firstWordMatch[2] ?? '';
    const headLower = head.toLowerCase();
    const tailBaseCol = bodyLead + head.length;

    const recordLineStart = (addr: number) => {
      if (!lineToAddress.has(lineNum)) {
        lineToAddress.set(lineNum, addr);
      }
    };

    // Directives
    if (headLower === '.const' || headLower === '.equ') {
      const eqMatch = tail.match(CONSTANT_DECLARATION_RE);
      if (!eqMatch) {
        errors.push({
          line: lineNum,
          column: bodyLead + 1,
          message: `Expected '${head} NAME = EXPRESSION'.`,
        });
        continue;
      }
      const constName = eqMatch[1];
      const exprText = eqMatch[2].trim();
      if (builtinNames.has(constName)) {
        errors.push({
          line: lineNum,
          column: bodyLead + 1,
          message: `Cannot redefine built-in hardware symbol '${constName}'.`,
        });
        continue;
      }
      if (symbols.has(constName)) {
        errors.push({
          line: lineNum,
          column: bodyLead + 1,
          message: `Duplicate symbol '${constName}'.`,
        });
        continue;
      }
      try {
        const val = evaluateExpr(exprText, symbols, unresolved.length);
        symbols.set(constName, val);
      } catch (err) {
        errors.push({
          line: lineNum,
          column: bodyLead + 1,
          message: err instanceof Error ? err.message : String(err),
        });
      }
      continue;
    }

    if (headLower === '.org') {
      try {
        const targetAddr = evaluateExpr(tail.trim(), symbols, unresolved.length);
        if (targetAddr < unresolved.length) {
          errors.push({
            line: lineNum,
            column: bodyLead + 1,
            message: `.org target (${targetAddr}) cannot move backwards from current address (${unresolved.length}).`,
          });
        } else if (targetAddr > layout.programCapacity) {
          errors.push({
            line: lineNum,
            column: bodyLead + 1,
            message: `.org target (${targetAddr}) exceeds Program RAM capacity (${layout.programCapacity}).`,
          });
        } else {
          recordLineStart(unresolved.length);
          while (unresolved.length < targetAddr) {
            unresolved.push({ value: 0, line: 0 });
          }
        }
      } catch (err) {
        errors.push({
          line: lineNum,
          column: bodyLead + 1,
          message: err instanceof Error ? err.message : String(err),
        });
      }
      continue;
    }

    if (headLower === '.fill') {
      const ops = splitOperands(tail);
      if (ops.length < 1 || ops.length > 2) {
        errors.push({
          line: lineNum,
          column: bodyLead + 1,
          message: `.fill expects 1 or 2 arguments: .fill count [, value].`,
        });
        continue;
      }
      try {
        const count = evaluateExpr(ops[0].expr, symbols, unresolved.length);
        const fillVal = ops[1] ? evaluateExpr(ops[1].expr, symbols, unresolved.length) : 0;
        if (count < 0 || unresolved.length + count > layout.programCapacity) {
          errors.push({
            line: lineNum,
            column: bodyLead + 1,
            message: `.fill count (${count}) exceeds available Program RAM (${layout.programCapacity}).`,
          });
        } else {
          recordLineStart(unresolved.length);
          for (let k = 0; k < count; k++) {
            unresolved.push({ value: fillVal, line: lineNum });
          }
        }
      } catch (err) {
        errors.push({
          line: lineNum,
          column: bodyLead + 1,
          message: err instanceof Error ? err.message : String(err),
        });
      }
      continue;
    }

    if (headLower === '.word' || headLower === '.data') {
      const ops = splitOperands(tail);
      if (ops.length === 0) {
        errors.push({
          line: lineNum,
          column: bodyLead + 1,
          message: `${head} requires at least one value.`,
        });
        continue;
      }
      const here = unresolved.length;
      recordLineStart(here);
      for (const op of ops) {
        if (!op.expr) {
          errors.push({
            line: lineNum,
            column: tailBaseCol + op.offset + 1,
            message: 'Missing value in .word directive.',
          });
          continue;
        }
        unresolved.push({
          expr: op.expr,
          line: lineNum,
          column: tailBaseCol + op.offset + 1,
          hereAddr: here,
        });
      }
      continue;
    }

    if (headLower === 'subleq' || headLower === 'sbn') {
      const ops = splitOperands(tail);
      if (ops.length !== 2 && ops.length !== 3) {
        errors.push({
          line: lineNum,
          column: bodyLead + 1,
          message: `'subleq' expects 2 or 3 operands (A, B [, C]), got ${ops.length}.`,
        });
        continue;
      }
      const instAddr = unresolved.length;
      recordLineStart(instAddr);
      for (const op of ops) {
        if (!op.expr) {
          errors.push({
            line: lineNum,
            column: tailBaseCol + op.offset + 1,
            message: 'Empty operand in subleq instruction.',
          });
          continue;
        }
        unresolved.push({
          expr: op.expr,
          line: lineNum,
          column: tailBaseCol + op.offset + 1,
          hereAddr: instAddr,
        });
      }
      if (ops.length === 2) {
        // Implicit fallthrough to next instruction
        unresolved.push({ value: instAddr + 3, line: lineNum });
      }
      continue;
    }

    if (head.startsWith('.') && !IDENT_RE.test(head)) {
      errors.push({
        line: lineNum,
        column: bodyLead + 1,
        message: `Unknown directive '${head}'.`,
      });
      continue;
    }

    if (headLower.startsWith('.') && !symbols.has(head)) {
      // Check if it looks like an unknown directive (e.g. .byte) vs local label reference
      if (['.byte', '.ascii', '.string', '.align', '.section', '.global', '.text'].includes(headLower)) {
        errors.push({
          line: lineNum,
          column: bodyLead + 1,
          message: `Unsupported directive '${head}'. Supported directives: .const, .word, .fill, .org.`,
        });
        continue;
      }
    }

    // Bare operands: the `subleq` mnemonic is optional since it is the only instruction.
    // `A, B` is an instruction falling through to the next one; any other count emits
    // one raw word per item (so `A, B, C` is the same as `subleq A, B, C`).
    const ops = splitOperands(body);
    const startAddr = unresolved.length;
    const isImplicitTwoOperandInstr = ops.length === 2 && ops.every((op) => op.expr);
    recordLineStart(startAddr);
    for (const op of ops) {
      if (!op.expr) {
        errors.push({
          line: lineNum,
          column: cursor + op.offset + 1,
          message: 'Empty expression before comma.',
        });
        continue;
      }
      unresolved.push({
        expr: op.expr,
        line: lineNum,
        column: cursor + op.offset + 1,
        hereAddr: startAddr,
      });
    }
    if (isImplicitTwoOperandInstr) {
      unresolved.push({ value: startAddr + 3, line: lineNum });
    }
  }

  // Literal pool: an operand `=expr` is the address of a cell holding expr. Each distinct value
  // is stored once, right after the program, so `=-5, count` needs no hand-written NEG_5 constant.
  const codeLength = unresolved.length;
  const poolValues: number[] = [];
  const poolIndexByValue = new Map<number, number>();
  const poolLines: number[] = [];
  const poolNames: string[] = [];
  const literalOf = (item: UnresolvedWord): number => {
    const value = evaluateExpr(item.expr.slice(1).trim(), symbols, item.hereAddr);
    let idx = poolIndexByValue.get(value);
    if (idx === undefined) {
      idx = poolValues.length;
      poolIndexByValue.set(value, idx);
      poolValues.push(value);
      poolLines.push(item.line);
      poolNames.push(`=${value}`);
    }
    return codeLength + idx;
  };

  const resolved = new Int32Array(codeLength);
  for (let addr = 0; addr < codeLength; addr++) {
    const item = unresolved[addr];
    if ('value' in item) {
      resolved[addr] = item.value | 0;
      continue;
    }
    try {
      const expr = item.expr.trim();
      resolved[addr] = expr.startsWith('=')
        ? literalOf(item)
        : evaluateExpr(item.expr, symbols, item.hereAddr);
    } catch (err) {
      errors.push({
        line: item.line,
        column: item.column,
        message: err instanceof Error ? err.message : String(err),
      });
    }
  }

  const totalLength = codeLength + poolValues.length;
  if (totalLength > layout.programCapacity) {
    errors.push({
      line: lines.length,
      column: 1,
      message: `The program (${formatBytes(totalLength)}) does not fit in the ${formatBytes(layout.programCapacity)} available for programs with ${formatBytes(memSize)} of RAM. Increase the RAM size in Settings.`,
    });
  }

  const words = new Int32Array(totalLength);
  const addressToLine = new Int32Array(totalLength);
  words.set(resolved, 0);
  for (let addr = 0; addr < codeLength; addr++) addressToLine[addr] = unresolved[addr].line;
  poolValues.forEach((value, i) => {
    const addr = codeLength + i;
    words[addr] = value | 0;
    addressToLine[addr] = poolLines[i];
    addressToLabels.set(addr, [poolNames[i]]);
  });

  return {
    ok: errors.length === 0,
    words,
    errors,
    warnings,
    addressToLine,
    lineToAddress,
    symbols,
    addressToLabels,
  };
}
