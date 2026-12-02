import { describe, expect, it } from 'vitest';
import {
  ensureSourceHasRomIcon,
  extractRomIcon,
  generateRandomRomIcon,
  resolveRomIcon,
  setSourceRomIcon,
} from './romIcon';
import { BUILTIN_PROGRAMS } from '../programs/presets';
import { assemble } from './assembler';

describe('ROM icons', () => {
  it('every built-in ROM declares its own icon in an @icon comment', () => {
    const icons = BUILTIN_PROGRAMS.map((p) => extractRomIcon(p.source));
    for (const icon of icons) expect(icon).toMatch(/^[0-9A-F]{9}$/);
    expect(new Set(icons).size).toBe(icons.length);
  });

  it('generates a valid 9-cell icon', () => {
    for (let i = 0; i < 50; i++) expect(generateRandomRomIcon()).toMatch(/^[0-9A-F]{9}$/);
  });

  it('adds an icon comment once and keeps it across re-ensures (export/re-import round trip)', () => {
    const { source, icon } = ensureSourceHasRomIcon('subleq Z, Z, HALT\nZ: .word 0\n');
    expect(source.startsWith('; @icon: ')).toBe(true);
    expect(extractRomIcon(source)).toBe(icon);
    const again = ensureSourceHasRomIcon(source);
    expect(again.source).toBe(source);
    expect(again.icon).toBe(icon);
    expect(assemble(source, 4096).ok).toBe(true);
  });

  it('replaces an existing icon in place instead of adding a second line', () => {
    const src = setSourceRomIcon('; @icon: 111-222-333\nsubleq Z, Z, HALT\nZ: .word 0', '89B0A0CCC');
    expect(src.match(/@icon/g)?.length).toBe(1);
    expect(extractRomIcon(src)).toBe('89B0A0CCC');
  });

  it('falls back to a stable icon when the source has none', () => {
    expect(resolveRomIcon('', 'user:1')).toBe(resolveRomIcon('', 'user:1'));
  });
});
