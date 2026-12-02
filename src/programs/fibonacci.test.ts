import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS } from './presets';

const fib = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:fibonacci')!;

const YELLOW = 10;
const CYAN = 12;
const MAGENTA = 14;
const WHITE = 7;
const SLATE = 5;
const NAVY = 1;
const AREA_START = 4 * 32; // rows 4..31
const MAX_N = 15;

function fibOf(n: number): number {
  // F(-1) = 1, F(0) = 0, F(1) = 1, ...
  let a = 1;
  let b = 0;
  for (let i = 0; i < n; i++) [a, b] = [b, a + b];
  return b;
}

function boot(memSize = 65536) {
  const asm = assemble(fib.source, memSize);
  expect(asm.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize });
  cpu.loadProgram(asm.words, true);
  const vram = cpu.layout.vramBase;
  const nAddr = asm.symbols.get('n')!;
  const modeAddr = asm.symbols.get('mode')!;

  const frame = (inputs: Partial<{ left: boolean; right: boolean; action: boolean }> = {}) => {
    cpu.setInputs({ left: false, right: false, action: false, ...inputs });
    const out = cpu.runSlice(100_000);
    expect(out.outcome).toBe('VBLANK');
    expect(cpu.fault).toBeNull();
  };
  /** Press and release a key: one frame held, one frame released. */
  const tap = (key: 'left' | 'right' | 'action') => {
    frame({ [key]: true });
    frame();
  };
  const areaCounts = () => {
    const counts = new Map<number, number>();
    for (let i = AREA_START; i < 1024; i++) {
      const c = cpu.mem[vram + i] & 15;
      counts.set(c, (counts.get(c) ?? 0) + 1);
    }
    return counts;
  };
  /** The area is filled row-major: exactly `runs` back to back, then black. */
  const expectArea = (runs: Array<[color: number, count: number]>) => {
    let i = AREA_START;
    for (const [color, count] of runs) {
      for (let k = 0; k < count; k++, i++) expect(cpu.mem[vram + i], `cell ${i}`).toBe(color);
    }
    for (; i < 1024; i++) expect(cpu.mem[vram + i], `cell ${i}`).toBe(0);
  };
  const pips = () => Array.from({ length: MAX_N }, (_, p) => cpu.mem[vram + 32 + 1 + 2 * p]);
  return {
    cpu,
    vram,
    frame,
    tap,
    areaCounts,
    expectArea,
    pips,
    n: () => cpu.mem[nAddr],
    mode: () => cpu.mem[modeAddr],
  };
}

describe('Fibonacci Explorer ROM', () => {
  it('assembles at 4K, 64K and 256K', () => {
    for (const memSize of [4096, 65536, 262144]) {
      expect(assemble(fib.source, memSize).errors, `@ ${memSize}`).toEqual([]);
    }
  });

  it('initial frame shows F(8) = 21 yellow cells, the HUD pips and the separator', () => {
    const r = boot();
    r.frame();
    expect(r.n()).toBe(8);
    r.expectArea([[YELLOW, 21]]);
    expect(r.pips()).toEqual([...Array(7).fill(YELLOW), WHITE, ...Array(7).fill(SLATE)]);
    for (let x = 0; x < 32; x++) expect(r.cpu.mem[r.vram + 96 + x]).toBe(NAVY);
    for (let x = 0; x < 32; x++) expect(r.cpu.mem[r.vram + x]).toBe(0);
  });

  it('Right advances exactly one step per press, even when held', () => {
    const r = boot();
    r.frame();
    for (let f = 0; f < 30; f++) r.frame({ right: true });
    expect(r.n()).toBe(9);
    r.expectArea([[YELLOW, 34]]);
    r.frame();
    expect(r.n()).toBe(9);
    r.tap('right');
    expect(r.n()).toBe(10);
    r.expectArea([[YELLOW, 55]]);
  });

  it('Left goes back and clamps at n = 1; Right clamps at n = 15 (F = 610)', () => {
    const r = boot();
    r.frame();
    for (let t = 0; t < 12; t++) r.tap('left');
    expect(r.n()).toBe(1);
    r.expectArea([[YELLOW, 1]]);
    expect(r.pips()).toEqual([WHITE, ...Array(14).fill(SLATE)]);

    for (let t = 0; t < 20; t++) {
      r.tap('right');
      const n = Math.min(2 + t, MAX_N);
      expect(r.n()).toBe(n);
      expect(r.areaCounts().get(YELLOW) ?? 0).toBe(fibOf(n));
    }
    expect(r.n()).toBe(MAX_N);
    r.expectArea([[YELLOW, 610]]);
    expect(r.pips()).toEqual([...Array(14).fill(YELLOW), WHITE]);
  });

  it('Action toggles stack mode: F(n-1) cyan cells then F(n-2) magenta cells, and back', () => {
    const r = boot();
    r.frame();
    // Holding Action toggles only once
    for (let f = 0; f < 10; f++) r.frame({ action: true });
    expect(r.mode()).toBe(1);
    r.frame();
    expect(r.cpu.status).toBe('RUNNING');
    r.expectArea([
      [CYAN, 13],
      [MAGENTA, 8],
    ]);
    expect(r.pips()).toEqual([...Array(7).fill(CYAN), WHITE, ...Array(7).fill(SLATE)]);

    // Every index, stack counts equal F(n-1) and F(n-2) and sum to F(n)
    for (let t = 0; t < 10; t++) r.tap('left');
    for (let n = 1; n <= MAX_N; n++) {
      expect(r.n()).toBe(n);
      r.expectArea([
        [CYAN, fibOf(n - 1)],
        [MAGENTA, n === 1 ? 1 : fibOf(n - 2)],
      ]);
      expect(fibOf(n - 1) + (n === 1 ? 1 : fibOf(n - 2))).toBe(fibOf(n));
      r.tap('right');
    }

    r.tap('action');
    expect(r.mode()).toBe(0);
    r.expectArea([[YELLOW, 610]]);
  });

  it('never faults or halts under long random input at 4K and 64K', () => {
    let seed = 777;
    const rand = () => {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff;
    };
    for (const memSize of [4096, 65536]) {
      const r = boot(memSize);
      let held = { left: false, right: false, action: false };
      for (let f = 0; f < 1500; f++) {
        if (f % 3 === 0) held = { left: rand() < 0.4, right: rand() < 0.5, action: rand() < 0.3 };
        r.frame(held);
        expect(r.n()).toBeGreaterThanOrEqual(1);
        expect(r.n()).toBeLessThanOrEqual(MAX_N);
        const counts = r.areaCounts();
        const drawn = (counts.get(YELLOW) ?? 0) + (counts.get(CYAN) ?? 0) + (counts.get(MAGENTA) ?? 0);
        expect(drawn).toBe(fibOf(r.n()));
      }
    }
  });
});
