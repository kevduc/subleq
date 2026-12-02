/** Any `; @icon: ...` comment line (also `#` / `//`, any case, colon optional), anywhere in the source. */
const ICON_LINE_RE = /^[ \t]*(?:;|#|\/\/)[ \t]*@icon\b[ \t]*:?[ \t]*([^\r\n]*?)[ \t]*\r?$/im;

const VIBRANT_INDICES = ['2', '3', '7', '8', '9', 'A', 'B', 'C', 'E', 'F'];

export function normalizeIconCode(raw: string): string | null {
  const hex = raw.replace(/[-\s_,.|/]/g, '').toUpperCase();
  if (/^[0-9A-F]{9}$/.test(hex)) {
    return hex;
  }
  return null;
}

export function formatIconComment(icon9: string): string {
  const clean = normalizeIconCode(icon9) ?? '89B0A07C7';
  return `; @icon: ${clean.slice(0, 3)}-${clean.slice(3, 6)}-${clean.slice(6, 9)}`;
}

export interface RomIconLine {
  /** 1-based source line of the `@icon` comment */
  line: number;
  /** Text after `@icon:` */
  value: string;
  /** Normalized 9-digit code, or null when the value is not 9 hex digits */
  icon: string | null;
}

/** Locates the first `@icon` comment line, valid or not, so the UI can flag a malformed one. */
export function findRomIconLine(source: string): RomIconLine | null {
  const match = ICON_LINE_RE.exec(source);
  if (!match) return null;
  const line = source.slice(0, match.index).split('\n').length;
  return { line, value: match[1], icon: normalizeIconCode(match[1]) };
}

export function extractRomIcon(source: string): string | null {
  return findRomIconLine(source)?.icon ?? null;
}

/**
 * Generates a crisp horizontally-symmetric 3x3 retro sprite icon using 2 vibrant palette colors.
 */
export function generateRandomRomIcon(rng: () => number = Math.random): string {
  const c1 = VIBRANT_INDICES[Math.floor(rng() * VIBRANT_INDICES.length)];
  let c2 = VIBRANT_INDICES[Math.floor(rng() * VIBRANT_INDICES.length)];
  if (c2 === c1) {
    c2 = VIBRANT_INDICES[(VIBRANT_INDICES.indexOf(c1) + 3) % VIBRANT_INDICES.length];
  }

  const pickCell = (probLit: number, usePrimary: boolean) => {
    if (rng() > probLit) return '0';
    return usePrimary ? c1 : c2;
  };

  // Ensure at least 4 lit pixels with left-right symmetry so it looks like a retro badge/sprite
  for (let attempt = 0; attempt < 10; attempt++) {
    const r0Side = pickCell(0.65, true);
    const r0Mid = pickCell(0.65, false);
    const r1Side = pickCell(0.75, false);
    const r1Mid = c1; // Always anchor center pixel for strong silhouette
    const r2Side = pickCell(0.65, true);
    const r2Mid = pickCell(0.6, false);

    const grid = `${r0Side}${r0Mid}${r0Side}${r1Side}${r1Mid}${r1Side}${r2Side}${r2Mid}${r2Side}`;
    const nonZero = grid.split('').filter((ch) => ch !== '0').length;
    if (nonZero >= 4 && nonZero <= 8) {
      return grid;
    }
  }
  return `${c1}0${c1}0${c2}0${c1}${c2}${c1}`;
}

export function setSourceRomIcon(source: string, icon9: string): string {
  const commentLine = formatIconComment(icon9);
  if (ICON_LINE_RE.test(source)) {
    return source.replace(ICON_LINE_RE, commentLine);
  }
  return `${commentLine}\n${source}`;
}

export function ensureSourceHasRomIcon(
  source: string,
  preferredIcon?: string
): { source: string; icon: string } {
  const existing = extractRomIcon(source);
  if (existing) {
    return { source, icon: existing };
  }
  const icon =
    (preferredIcon ? normalizeIconCode(preferredIcon) : null) ?? generateRandomRomIcon();
  return {
    source: setSourceRomIcon(source, icon),
    icon,
  };
}

/** Deterministic PRNG (mulberry32) seeded from a string, for stable fallback icons. */
function seededRng(seed: string): () => number {
  let h = 2166136261;
  for (let i = 0; i < seed.length; i++) {
    h = Math.imul(h ^ seed.charCodeAt(i), 16777619);
  }
  return () => {
    h = (h + 0x6d2b79f5) | 0;
    let t = Math.imul(h ^ (h >>> 15), 1 | h);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/** Icon from the source's `; @icon:` comment, else from `fallbackSource` (e.g. the built-in ROM), else a stable icon derived from `fallbackSeed`. */
export function resolveRomIcon(source: string, fallbackSeed: string, fallbackSource?: string): string {
  return (
    extractRomIcon(source) ??
    (fallbackSource ? extractRomIcon(fallbackSource) : null) ??
    generateRandomRomIcon(seededRng(fallbackSeed))
  );
}
