import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS } from './presets';

const fib = (k: number) => {
  let [a, b] = [1, 0];
  for (let i = 0; i < k; i++) [a, b] = [b, a + b];
  return b;
};

function boot() {
  const prog = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:fibonacci')!;
  const asm = assemble(prog.source, 4096);
  expect(asm.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize: 4096 });
  cpu.loadProgram(asm.words, true);
  cpu.runSlice(200_000);
  const v = cpu.layout.vramBase;
  const row = (y: number) => Array.from(cpu.mem.slice(v + y * 32, v + y * 32 + 32));
  const tap = (key: 'left' | 'right' | 'up' | 'down' | 'action') => {
    cpu.setInputs({ [key]: true });
    cpu.runSlice(200_000);
    cpu.setInputs({ [key]: false });
    cpu.runSlice(200_000);
  };
  const n = () => cpu.mem[asm.symbols.get('n')!];
  return { cpu, row, tap, n };
}

describe('Fibonacci Explorer ROM', () => {
  it('lists F(n), F(n+1), ... as bars stacked vertically, wrapping long bars', () => {
    const { row } = boot();
    // n = 8: F(8) = 21 on row 1, gap, F(9) = 34 on rows 3-4, gap, F(10) = 55 on rows 6-7
    expect(row(1).filter((c) => c === 10)).toHaveLength(21);
    expect(row(2).every((c) => c === 0)).toBe(true);
    expect(row(3).filter((c) => c === 9)).toHaveLength(32);
    expect(row(4).filter((c) => c === 9)).toHaveLength(2);
    expect(row(6).filter((c) => c === 10).length + row(7).filter((c) => c === 10).length).toBe(55);
    expect(row(0).filter((c) => c === 7)).toHaveLength(8); // index pips
  });

  it('scrolls one item per press with arrows, clamped to 1..16', () => {
    const { cpu, tap, n } = boot();
    tap('right');
    expect(n()).toBe(9);
    tap('down');
    expect(n()).toBe(10);
    cpu.setInputs({ right: true });
    for (let f = 0; f < 20; f++) cpu.runSlice(200_000);
    cpu.setInputs({ right: false });
    expect(n()).toBe(11); // holding does not repeat
    for (let i = 0; i < 20; i++) tap('up');
    expect(n()).toBe(1);
    for (let i = 0; i < 20; i++) tap('right');
    expect(n()).toBe(16);
  });

  it('stack mode shows F(n-1) and F(n-2) above a sum line, and F(n) built from both', () => {
    const { row, tap } = boot();
    tap('action');
    // n = 8: F(7) = 13 cyan, F(6) = 8 magenta, sum line, then 13 cyan + 8 magenta = F(8) = 21
    expect(row(1).filter((c) => c === 12)).toHaveLength(fib(7));
    expect(row(3).filter((c) => c === 14)).toHaveLength(fib(6));
    expect(row(5).every((c) => c === 5)).toBe(true);
    expect(row(7).slice(0, 13).every((c) => c === 12)).toBe(true);
    expect(row(7).slice(13, 21).every((c) => c === 14)).toBe(true);
    expect(row(7).slice(21).every((c) => c === 0)).toBe(true);
    expect(row(0).slice(8).every((c) => c === 0)).toBe(true); // no stray marker pixels
    tap('action');
    expect(row(1).filter((c) => c === 10)).toHaveLength(21);
  });

  it('never faults under random input', () => {
    const { cpu } = boot();
    let seed = 7;
    const rand = () => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff);
    for (let f = 0; f < 1500; f++) {
      if (f % 3 === 0) {
        cpu.setInputs({ left: rand() < 0.3, right: rand() < 0.3, up: rand() < 0.2, down: rand() < 0.2, action: rand() < 0.2 });
      }
      expect(cpu.runSlice(200_000).outcome).toBe('VBLANK');
    }
  });
});
