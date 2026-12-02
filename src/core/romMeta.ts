/**
 * ROM metadata lives in the source as comment lines: `; @key: value` (also `#` / `//`,
 * any case, colon optional), e.g. `; @icon: 89B-0A0-CCC` or `; @desc: Classic brick breaker.`
 * Being plain comments, they survive export / import and never affect assembly.
 */
export function extractRomMeta(source: string, key: string): string | null {
  const re = new RegExp(`^[ \\t]*(?:;|#|//)[ \\t]*@${key}\\b[ \\t]*:?[ \\t]*([^\\r\\n]*?)[ \\t]*\\r?$`, 'im');
  const match = re.exec(source);
  return match && match[1] ? match[1] : null;
}

/** Description from a `; @desc:` line, or '' when the source has none. */
export function romDescription(source: string): string {
  return extractRomMeta(source, 'desc') ?? '';
}

const TITLE_LINE = /^[ \t]*(?:;|#|\/\/)[ \t]*@title(?=[: \t\r\n]|$)[ \t]*(?::[ \t]?)?([^\r\n]*)(?=\r?$)/im;

/** Retain spaces while the header input is being edited. */
export function romTitleText(source: string): string | null {
  return TITLE_LINE.exec(source)?.[1] ?? null;
}

export function romTitle(source: string): string {
  return romTitleText(source)?.trim() ?? '';
}

export function formatTitleComment(title: string): string {
  return `; @title: ${title.replace(/[\r\n]+/g, ' ')}`;
}

export function setSourceRomTitle(source: string, title: string): string {
  const line = formatTitleComment(title);
  if (TITLE_LINE.test(source)) return source.replace(TITLE_LINE, () => line);
  const newline = source.includes('\r\n') ? '\r\n' : '\n';
  return `${line}${newline}${source}`;
}

export function ensureSourceHasRomTitle(source: string, fallback: string): string {
  return romTitle(source) ? source : setSourceRomTitle(source, fallback);
}
