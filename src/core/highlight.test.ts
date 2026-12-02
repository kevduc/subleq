import { describe, expect, it } from 'vitest';
import { highlightLine } from './highlight';
import { BUILTIN_PROGRAMS } from '../programs/presets';

const kinds = (line: string) =>
  highlightLine(line)
    .filter((t) => t.text.trim())
    .map((t) => [t.text.trim(), t.kind]);

describe('syntax highlighter', () => {
  it('classifies labels, mnemonics, symbols, numbers and comments', () => {
    expect(kinds('loop:  subleq ptr, Z, HALT  ; go')).toEqual([
      ['loop:', 'label'],
      ['subleq', 'mnemonic'],
      ['ptr', 'ident'],
      [',', 'punct'],
      ['Z', 'ident'],
      [',', 'punct'],
      ['HALT', 'builtin'],
      ['; go', 'comment'],
    ]);
    expect(kinds('NEG_ROW1: .word -(VRAM + 32)')).toEqual([
      ['NEG_ROW1:', 'label'],
      ['.word', 'directive'],
      ['-(', 'punct'],
      ['VRAM', 'builtin'],
      ['+', 'punct'],
      ['32', 'number'],
      [')', 'punct'],
    ]);
    expect(kinds('9 10 0x1F')).toEqual([['9', 'number'], ['10', 'number'], ['0x1F', 'number']]);
    expect(kinds('; @icon: 89B-0A0-CCC')).toEqual([['; @icon: 89B-0A0-CCC', 'meta']]);
    expect(kinds('; @desc: A demo')).toEqual([['; @desc: A demo', 'meta']]);
  });

  it('never loses or reorders characters', () => {
    for (const prog of BUILTIN_PROGRAMS) {
      for (const line of prog.source.split(/\r?\n/)) {
        expect(highlightLine(line).map((t) => t.text).join('')).toBe(line);
      }
    }
  });
});
