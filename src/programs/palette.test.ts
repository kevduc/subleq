import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS } from './presets';

const DIRS: Array<[number, number]> = [[1, 1], [1, 0], [1, -1], [0, -1], [-1, -1], [-1, 0], [-1, 1], [0, 1]]; // [A, B]

function boot() {
  const prog = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:palette')!;
  const asm = assemble(prog.source, 4096);
  expect(asm.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize: 4096 });
  cpu.loadProgram(asm.words, true);
  cpu.runSlice(100_000);
  const v = cpu.layout.vramBase;
  const tap = (key: 'up' | 'down') => {
    cpu.setInputs({ [key]: true });
    cpu.runSlice(100_000);
    cpu.setInputs({ [key]: false });
    cpu.runSlice(100_000);
  };
  /** Every cell differs from cell (0,0) by A*row + B*col (mod 16). */
  const matches = ([a, b]: [number, number]) => {
    const base = cpu.mem[v];
    for (let r = 0; r < 32; r++)
      for (let c = 0; c < 32; c++)
        if ((((cpu.mem[v + r * 32 + c] - base - a * r - b * c) % 16) + 16) % 16 !== 0) return false;
    return true;
  };
  return { prog, cpu, tap, matches };
}

describe('16-Color Plasma ROM', () => {
  it('mixes subleq-prefixed and bare instructions, and uses = literals', () => {
    const { prog } = boot();
    expect(prog.source).toMatch(/^\s+subleq \S/m);
    expect(prog.source).toMatch(/^\s+(?!subleq)[A-Za-z_=][^:\n]*,/m);
    expect(prog.source).toMatch(/=-?\d/);
  });

  it('Up/Down rotate the stripe direction one 45-degree step per press', () => {
    const { tap, matches } = boot();
    expect(matches(DIRS[0])).toBe(true);
    tap('up');
    expect(matches(DIRS[1])).toBe(true);
    tap('up');
    expect(matches(DIRS[2])).toBe(true);
    tap('down');
    tap('down');
    tap('down');
    expect(matches(DIRS[7])).toBe(true); // wraps around
  });

  it('never faults and stays well within the frame budget', () => {
    const { cpu } = boot();
    for (let f = 0; f < 600; f++) {
      if (f % 5 === 0) cpu.setInputs({ up: f % 15 === 0, down: f % 25 === 0, left: f % 2 === 0, action: f % 7 === 0 });
      const out = cpu.runSlice(60_000);
      expect(out.outcome).toBe('VBLANK');
    }
  });
});
