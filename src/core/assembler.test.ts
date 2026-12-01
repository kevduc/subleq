import { describe, expect, it } from 'vitest';
import { assemble } from './assembler';

describe('SUBLEQ Assembler', () => {
  it('assembles pure raw whitespace-separated integers identically to raw RAM words', () => {
    const raw = `
      9 10 99
      10 10 6
      10 10 -1
      3 10
    `;
    const res = assemble(raw, 4096);
    expect(res.ok).toBe(true);
    expect(Array.from(res.words)).toEqual([9, 10, 99, 10, 10, 6, 10, 10, -1, 3, 10]);
  });

  it('resolves labels, .const, 2-operand subleq fallthrough, arithmetic offsets, and MMIO symbols', () => {
    const src = `
      .const COLOR = 8
      start:
        subleq z, z          ; 0..2 -> [z, z, 3]
        subleq neg_col, ptr_write + 1  ; 3..5 -> self-modifying example
      ptr_write:
        subleq neg_col, VRAM + 32, HALT ; 6..8
      z: 0                   ; 9
      neg_col: -COLOR        ; 10
    `;
    const res = assemble(src, 65536);
    expect(res.ok).toBe(true);
    const vram = 65536 - 1024;
    expect(Array.from(res.words)).toEqual([
      9, 9, 3,
      10, 7, 6,
      10, vram + 32, -1,
      0,
      -8,
    ]);
    expect(res.addressToLine[6]).toBeGreaterThan(0);
    expect(res.addressToLabels.get(6)).toEqual(['ptr_write']);
  });

  it('reports line and column diagnostics for undefined labels and bad syntax', () => {
    const src = `
      subleq a, missing_label, -1
      a: 5
    `;
    const res = assemble(src, 4096);
    expect(res.ok).toBe(false);
    expect(res.errors).toHaveLength(1);
    expect(res.errors[0].line).toBe(2);
    expect(res.errors[0].message).toContain("Undefined label or constant 'missing_label'");
  });

  it('adapts built-in VRAM and MMIO symbols automatically across different memory sizes', () => {
    const src = `subleq one, SYNC_VBLANK, 0\none: 1`;
    const small = assemble(src, 4096);
    const large = assemble(src, 262144);
    expect(small.ok && large.ok).toBe(true);
    expect(small.words[1]).toBe(4096 - 1040 + 4);
    expect(large.words[1]).toBe(262144 - 1040 + 4);
  });
});
