import { describe, expect, it } from 'vitest';
import { collectHighlightSymbols, highlightLine } from './highlight';
import { BUILTIN_PROGRAMS } from '../programs/presets';

const kinds = (line: string, symbols?: ReturnType<typeof collectHighlightSymbols>) =>
  highlightLine(line, symbols)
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
      ['HALT', 'constant'],
      ['; go', 'comment'],
    ]);
    expect(kinds('NEG_ROW1: .word -(VRAM + 32)')).toEqual([
      ['NEG_ROW1:', 'label'],
      ['.word', 'directive'],
      ['-(', 'punct'],
      ['VRAM', 'register'],
      ['+', 'punct'],
      ['32', 'number'],
      [')', 'punct'],
    ]);
    expect(kinds('9 10 0x1F')).toEqual([['9', 'number'], ['10', 'number'], ['0x1F', 'number']]);
    expect(kinds('; @icon: 89B-0A0-CCC')).toEqual([['; @icon: 89B-0A0-CCC', 'meta']]);
    expect(kinds('; @desc: A demo')).toEqual([['; @desc: A demo', 'meta']]);
  });

  it('colors forward and dotted labels, constants and mapped registers inside operands', () => {
    const symbols = collectHighlightSymbols([
      'top: alias: .CoNsT STRIDE = DISPLAY_W',
      '.equ HEIGHT 32',
      '  ; ignored: .const COMMENTED = 10',
      '.next: .word 0',
    ]);
    expect(kinds('.const STRIDE = DISPLAY_W', symbols)).toEqual([
      ['.const', 'directive'], ['STRIDE', 'constant'], ['=', 'punct'], ['DISPLAY_W', 'constant'],
    ]);
    expect(kinds('subleq =-(STRIDE + HEIGHT), SND1_LEN, .next', symbols)).toEqual([
      ['subleq', 'mnemonic'], ['=-(', 'punct'], ['STRIDE', 'constant'], ['+', 'punct'],
      ['HEIGHT', 'constant'], ['),', 'punct'], ['SND1_LEN', 'register'], [',', 'punct'],
      ['.next', 'label-ref'],
    ]);
    expect(kinds('.next, IN_LEFT, alias', symbols)).toEqual([
      ['.next', 'label-ref'], [',', 'punct'], ['IN_LEFT', 'register'], [',', 'punct'], ['alias', 'label-ref'],
    ]);
    expect(kinds('COMMENTED, ignored, stride', symbols)).toEqual([
      ['COMMENTED', 'ident'], [',', 'punct'], ['ignored', 'ident'], [',', 'punct'], ['stride', 'ident'],
    ]);
  });

  it('never loses or reorders characters', () => {
    for (const prog of BUILTIN_PROGRAMS) {
      const lines = prog.source.split(/\r?\n/);
      const symbols = collectHighlightSymbols(lines);
      for (const line of lines) {
        expect(highlightLine(line, symbols).map((t) => t.text).join('')).toBe(line);
      }
    }
  });
});
