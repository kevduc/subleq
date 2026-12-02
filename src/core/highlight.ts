import { createBuiltinSymbols } from './assembler';

export type TokenKind =
  | 'plain'
  | 'comment'
  | 'meta'
  | 'label'
  | 'mnemonic'
  | 'directive'
  | 'number'
  | 'builtin'
  | 'ident'
  | 'punct';

export interface HighlightToken {
  text: string;
  kind: TokenKind;
}

const MNEMONICS = new Set(['subleq', 'sbn']);
const BUILTINS = new Set(createBuiltinSymbols().keys());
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
  /(\s+)|([A-Za-z_.][A-Za-z0-9_.]*\s*:)|(0[xX][0-9a-fA-F_]+|0[bB][01_]+|[0-9][0-9_]*)|([A-Za-z_.$?][A-Za-z0-9_.$?]*)|([\s\S])/g;

/** Splits one source line into colored tokens. Concatenated token texts equal the line. */
export function highlightLine(line: string): HighlightToken[] {
  const tokens: HighlightToken[] = [];
  const cut = commentStart(line);
  const code = line.slice(0, cut);

  let seenWord = false; // first word after labels is the mnemonic / directive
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
      if (!seenWord && MNEMONICS.has(lower)) kind = 'mnemonic';
      else if (!seenWord && DIRECTIVE_RE.test(text)) kind = 'directive';
      else if (BUILTINS.has(text)) kind = 'builtin';
      else kind = 'ident';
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
