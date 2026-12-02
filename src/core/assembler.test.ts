import { describe, expect, it } from 'vitest';
import { assemble } from './assembler';
import { SubleqCPU } from './cpu';

describe('SUBLEQ Assembler', () => {
  it('assembles pure raw whitespace-separated integers identically to raw RAM words', () => {
    const raw = `
      9 10 99
      10 10 6
      10 10 -1
      .word 3, 10
    `;
    const res = assemble(raw, 4096);
    expect(res.ok).toBe(true);
    expect(Array.from(res.words)).toEqual([9, 10, 99, 10, 10, 6, 10, 10, -1, 3, 10]);
  });

  it('makes the subleq mnemonic optional (bare 2 operands fall through, 3 are explicit)', () => {
    const withMnemonic = `
      start: subleq z, z
             subleq one, z, start
      z: .word 0
      one: .word 1
    `;
    const bare = `
      start: z, z
             one, z, start
      z: .word 0
      one: .word 1
    `;
    const a = assemble(withMnemonic, 4096);
    const b = assemble(bare, 4096);
    expect(b.ok).toBe(true);
    expect(Array.from(b.words)).toEqual(Array.from(a.words));
    expect(Array.from(b.words.slice(0, 3))).toEqual([6, 6, 3]);
    // 1 or 4+ bare items stay raw words
    expect(Array.from(assemble('7\n1 2 3 4', 4096).words)).toEqual([7, 1, 2, 3, 4]);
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

describe('literal pool (=expr operands)', () => {
  it('stores each distinct literal once after the code and points operands at it', () => {
    const src = [
      'start: =-5, count', // count += 5
      '  subleq =1, count', // count -= 1 (the subleq keyword stays optional)
      '  =-5, count, HALT',
      'count: .word 0',
    ].join('\n');
    const res = assemble(src, 4096);
    expect(res.errors).toEqual([]);
    // code: 3 instructions (9 words) + count (1) = 10 words; pool: -5 at 10, 1 at 11
    expect(Array.from(res.words)).toEqual([10, 9, 3, 11, 9, 6, 10, 9, -1, 0, -5, 1]);
    expect(res.addressToLabels.get(10)).toEqual(['=-5']);
  });

  it('evaluates literal expressions with symbols and runs correctly', () => {
    const src = [
      '  =-(VRAM + 2), ptr', // ptr = VRAM + 2
      '  ptr, Z',
      '  Z, op + 1', // patch target
      'op: =-7, 0', // mem[ptr] += 7
      '  Z, Z, HALT',
      'ptr: .word 0',
      'Z: .word 0',
    ].join('\n');
    const res = assemble(src, 4096);
    expect(res.errors).toEqual([]);
    const cpu = new SubleqCPU({ memSize: 4096 });
    cpu.loadProgram(res.words, true);
    cpu.runSlice(100);
    expect(cpu.status).toBe('HALTED');
    expect(cpu.mem[cpu.layout.vramBase + 2]).toBe(7);
  });

  it('reports bad literal expressions on the right line', () => {
    const res = assemble('Z, Z\n=nope, Z\nZ: .word 0', 4096);
    expect(res.ok).toBe(false);
    expect(res.errors.map((e) => e.line)).toEqual([2]);
  });
});
