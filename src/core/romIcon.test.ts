import { describe, expect, it } from 'vitest';
import {
  ensureSourceHasRomIcon,
  extractRomIcon,
  findRomIconLine,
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

describe('@icon parsing', () => {
  it('accepts any case, separators, CRLF, and lines anywhere in the file', () => {
    const pad = Array.from({ length: 40 }, () => 'Z, Z').join('\n');
    expect(extractRomIcon(`${pad}\n; @ICON: 123-456-789`)).toBe('123456789');
    expect(extractRomIcon('# @icon 1 2 3 4 5 6 7 8 9')).toBe('123456789');
    expect(extractRomIcon('// @icon: abc_def_012\r\nZ, Z')).toBe('ABCDEF012');
    expect(extractRomIcon('; @icon: 89B-0A0-CCC\r\n  dead, dead')).toBe('89B0A0CCC');
  });

  it('reports a malformed @icon line with its line number', () => {
    expect(findRomIconLine('Z, Z\n; @icon: 89B-0A0-CC\n')).toEqual({
      line: 2,
      value: '89B-0A0-CC',
      icon: null,
    });
    expect(findRomIconLine('Z, Z')).toBeNull();
  });
});
