import { CONSTANT_DECLARATION_RE, createBuiltinSymbols, LEADING_LABEL_RE } from './assembler';

export type TokenKind =
  | 'plain'
  | 'comment'
  | 'meta'
  | 'label'
  | 'label-ref'
  | 'mnemonic'
  | 'directive'
  | 'number'
  | 'constant'
  | 'register'
  | 'ident'
  | 'punct';

export interface HighlightToken {
  text: string;
  kind: TokenKind;
}

type SymbolKind = 'label-ref' | 'constant';

const MNEMONICS = new Set(['subleq', 'sbn']);
const BUILTINS = new Set(createBuiltinSymbols().keys());
const REGISTERS = new Set([...BUILTINS].filter(
  (name) => /^(IN_|SND)/.test(name) || name === 'SYNC_VBLANK' || name === 'VRAM',
));
const DIRECTIVES = new Set(['.const', '.equ', '.org', '.word', '.data', '.fill']);
const CONSTANT_DIRECTIVE_RE = /^\s*\.(?:const|equ)(?=\s)/i;
const DIRECTIVE_RE = /^\.[A-Za-z]+$/;

/** Index where a comment starts (`;`, `#` or `//`), mirroring the assembler's rule. */
function commentStart(line: string): number {
  let cut = line.length;
  for (const marker of [';', '#', '//']) {
    const at = line.indexOf(marker);
    if (at !== -1 && at < cut) cut = at;
  }
  return cut;
}

// whitespace | label definition | number | identifier | anything else (one char)
const CODE_TOKEN_RE =
  /(\s+)|([A-Za-z_.][A-Za-z0-9_.]*\s*:)|(0[xX][0-9a-fA-F_]+|0[bB][01_]+|[0-9][0-9_]*)|([A-Za-z_.][A-Za-z0-9_.]*|[$?])|([\s\S])/g;

/** Read declarations once per edit so visible operands can resolve even distant labels. */
export function collectHighlightSymbols(lines: readonly string[]): ReadonlyMap<string, SymbolKind> {
  const symbols = new Map<string, SymbolKind>();
  for (const line of lines) {
    let code = line.slice(0, commentStart(line));
    let match = code.match(LEADING_LABEL_RE);
    while (match) {
      if (!symbols.has(match[2])) symbols.set(match[2], 'label-ref');
      code = code.slice(match[0].length);
      match = code.match(LEADING_LABEL_RE);
    }
    const directive = code.match(CONSTANT_DIRECTIVE_RE);
    const constant = directive && code.slice(directive[0].length).match(CONSTANT_DECLARATION_RE);
    if (constant && !symbols.has(constant[1])) symbols.set(constant[1], 'constant');
  }
  return symbols;
}

/** Splits one source line into colored tokens. Concatenated token texts equal the line. */
export function highlightLine(
  line: string,
  symbols?: ReadonlyMap<string, SymbolKind>,
): HighlightToken[] {
  const tokens: HighlightToken[] = [];
  const cut = commentStart(line);
  const code = line.slice(0, cut);

  let seenWord = false; // first word after labels is the mnemonic / directive
  let expectConstantName = false;
  CODE_TOKEN_RE.lastIndex = 0;
  let m: RegExpExecArray | null;
  while ((m = CODE_TOKEN_RE.exec(code)) !== null) {
    const [text, ws, labelDef, num, ident] = m;
    let kind: TokenKind;
    if (ws) kind = 'plain';
    else if (labelDef && !seenWord) kind = 'label';
    else if (num) {
      kind = 'number';
      seenWord = true;
    } else if (ident || labelDef) {
      const lower = text.toLowerCase();
      const declaredKind = symbols?.get(text);
      if (!seenWord && MNEMONICS.has(lower)) kind = 'mnemonic';
      else if (!seenWord && (DIRECTIVES.has(lower) || (!declaredKind && DIRECTIVE_RE.test(text)))) {
        kind = 'directive';
        expectConstantName = lower === '.const' || lower === '.equ';
      } else if (expectConstantName) {
        kind = 'constant';
        expectConstantName = false;
      } else if (REGISTERS.has(text)) kind = 'register';
      else if (BUILTINS.has(text) || text === '$' || text === '?') kind = 'constant';
      else kind = declaredKind ?? 'ident';
      seenWord = true;
    } else {
      kind = 'punct';
      seenWord = true;
    }
    const last = tokens[tokens.length - 1];
    if (last && last.kind === kind) last.text += text;
    else tokens.push({ text, kind });
  }

  if (cut < line.length) {
    const comment = line.slice(cut);
    // ROM metadata lines (`; @icon: ...`, `; @desc: ...`, any `@name`) get their own color
    tokens.push({ text: comment, kind: /^(;|#|\/\/)\s*@[a-z]+\b/i.test(comment) ? 'meta' : 'comment' });
  }
  return tokens;
}
