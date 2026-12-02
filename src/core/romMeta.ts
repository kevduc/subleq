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
