import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { InputState, SubleqCPU } from '../core/cpu';
import lifeLab from './lifeLab.asm?raw';

function boot() {
  const program = assemble(lifeLab, 4096);
  expect(program.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize: 4096, rngSeed: 42 });
  cpu.loadProgram(program.words, true);
  const address = (name: string) => program.symbols.get(name)!;
  const read = (name: string) => cpu.mem[address(name)];
  const base = cpu.layout.vramBase;
  const pixel = (x: number, y: number) => cpu.mem[base + y * 32 + x];
  const setBoard = (cells: [number, number][]) => {
    cpu.mem.fill(0, base + 3 * 32, base + 30 * 32);
    for (const [x, y] of cells) cpu.poke(base + y * 32 + x, 11);
  };
  const frame = (input: Partial<InputState> = {}) => {
    cpu.setInputs({ left: false, right: false, up: false, down: false, action: false, ...input });
    expect(cpu.runSlice(100_000).outcome, cpu.fault?.message).toBe('VBLANK');
  };
  const advance = () => {
    cpu.poke(address('wait'), 0);
    frame();
  };
  const liveCells = () => [...cpu.mem.subarray(base + 3 * 32, base + 30 * 32)]
    .flatMap((value, offset) => value === 11 ? [offset] : []);
  frame();
  return { read, pixel, frame, advance, setBoard, liveCells };
}

describe('Life Lab ROM', () => {
  it('advances an oscillator and a still life simultaneously', () => {
    const { advance, pixel, read, setBoard } = boot();
    setBoard([[10, 11], [11, 11], [12, 11], [20, 20], [21, 20], [20, 21], [21, 21]]);
    advance();
    expect(read('generation')).toBe(1);
    expect([10, 11, 12].map((x) => pixel(x, 11))).toEqual([0, 11, 0]);
    expect([10, 11, 12].map((y) => pixel(11, y))).toEqual([11, 11, 11]);
    expect([pixel(20, 20), pixel(21, 20), pixel(20, 21), pixel(21, 21)]).toEqual([11, 11, 11, 11]);
    advance();
    expect([10, 11, 12].map((x) => pixel(x, 11))).toEqual([11, 11, 11]);
  });

  it('keeps the border dead and moves a glider one diagonal cell per four generations', () => {
    const { setBoard, advance, pixel, liveCells } = boot();
    setBoard([[6, 5], [7, 6], [5, 7], [6, 7], [7, 7]]);
    for (let generation = 0; generation < 4; generation++) advance();
    expect(liveCells()).toEqual([[7, 6], [8, 7], [6, 8], [7, 8], [8, 8]].map(([x, y]) => (y - 3) * 32 + x));

    setBoard([[30, 10], [30, 11], [30, 12]]);
    advance();
    expect([pixel(1, 11), pixel(29, 11), pixel(30, 11), pixel(31, 11)]).toEqual([0, 11, 11, 0]);
  });

  it('pauses, cycles seeds, and applies the chosen generation speed', () => {
    const { frame, read, pixel, advance, liveCells } = boot();
    frame({ action: true });
    expect(read('paused')).toBe(1);
    expect(pixel(30, 0)).toBe(10);
    for (let i = 0; i < 20; i++) frame({ action: true });
    expect(read('generation')).toBe(0);

    frame({ right: true });
    expect(read('preset')).toBe(2);
    const pulsar = liveCells();
    expect(pulsar).toHaveLength(48);
    frame({ up: true });
    expect(read('speed')).toBe(4);
    expect(read('wait')).toBe(5);
    frame({ action: true });
    expect(read('paused')).toBe(0);
    expect(pixel(30, 0)).toBe(11);
    for (let i = 0; i < 5; i++) frame();
    expect(read('generation')).toBe(1);
    advance();
    advance();
    expect(liveCells()).toEqual(pulsar);

    frame({ left: true });
    frame();
    frame({ left: true });
    expect(read('preset')).toBe(5);
    expect(read('generation')).toBe(0);
    expect(liveCells().length).toBeGreaterThan(90);
    expect(liveCells().length).toBeLessThan(180);
  });
});
