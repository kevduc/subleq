import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS } from './presets';

type Key = 'left' | 'right' | 'up' | 'down';

function boot() {
  const prog = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:snake')!;
  const asm = assemble(prog.source, 4096);
  expect(asm.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize: 4096 });
  cpu.loadProgram(asm.words, true);
  cpu.runSlice(200_000);
  const v = cpu.layout.vramBase;
  const sym = (name: string) => cpu.mem[asm.symbols.get(name)!];
  const cell = (x: number, y: number) => cpu.mem[v + y * 32 + x];
  const frames = (n: number) => {
    for (let f = 0; f < n; f++) expect(cpu.runSlice(200_000).outcome).toBe('VBLANK');
  };
  const press = (key: Key) => {
    cpu.setInputs({ [key]: true });
    frames(1);
    cpu.setInputs({ [key]: false });
  };
  const headXY = () => {
    const a = sym('head') - v;
    return [a % 32, Math.floor(a / 32)];
  };
  return { cpu, v, sym, cell, frames, press, headXY };
}

describe('Snake ROM', () => {
  it('draws walls, a 3-cell snake and food, and waits for the first arrow', () => {
    const { cell, frames, sym } = boot();
    expect(cell(0, 1)).toBe(5);
    expect(cell(31, 20)).toBe(5);
    expect(cell(10, 31)).toBe(5);
    expect([cell(14, 16), cell(15, 16), cell(16, 16)]).toEqual([3, 3, 11]);
    frames(60);
    expect(cell(16, 16)).toBe(11); // still waiting
    expect(sym('started')).toBe(0);
  });

  it('moves, turns, never reverses straight back, and grows when eating', () => {
    const { cpu, v, sym, frames, press, headXY } = boot();
    press('right');
    frames(8 * 3);
    expect(headXY()).toEqual([19, 16]);
    press('left'); // straight back: ignored
    frames(8);
    expect(headXY()).toEqual([20, 16]);
    press('up');
    frames(8);
    expect(headXY()).toEqual([20, 15]);

    // put food right in front of the head and eat it
    const ahead = sym('head') - 32;
    cpu.mem[ahead] = 8;
    const length = () => (sym('head_i') - sym('tail_i') + 256) % 256;
    const before = length();
    frames(8);
    expect(sym('head')).toBe(ahead);
    expect(length()).toBe(before + 1);
    expect(sym('score')).toBe(1);
    expect(cpu.mem[v + 0]).toBe(11); // score pip
    expect(sym('SND0_VOL')).toBeGreaterThan(0);
  });

  it('crashing into a wall ends the game, flashes the snake, and Space restarts', () => {
    const { cpu, sym, cell, frames, press } = boot();
    press('up');
    frames(8 * 20); // runs into the top wall
    frames(80); // crash flashes
    expect(cell(14, 16)).toBe(0); // the snake moved away from the start...
    const crimson = Array.from({ length: 1024 }, (_, i) => cell(i % 32, Math.floor(i / 32))).filter((c) => c === 8);
    expect(crimson.length).toBeGreaterThanOrEqual(3); // ...and is painted crimson (plus the food)
    press('right');
    frames(5);
    expect(sym('started')).toBe(1); // still in the crash screen: arrows do nothing
    cpu.setInputs({ action: true });
    frames(2);
    cpu.setInputs({ action: false });
    frames(2);
    expect(sym('started')).toBe(0);
    expect(cell(16, 16)).toBe(11); // fresh snake
  });

  it('buffers quick turns even while the original direction is still held', () => {
    const { cpu, frames, press, headXY } = boot();
    cpu.setInputs({ right: true });
    frames(1);
    press('up');
    press('down'); // would reverse the queued up turn
    press('left');
    frames(4);
    expect(headXY()).toEqual([16, 15]);
    frames(8);
    expect(headXY()).toEqual([15, 15]);
    frames(8);
    expect(headXY()).toEqual([14, 15]);
  });

  it('checks both arrows pressed in the same frame', () => {
    const { cpu, frames, headXY } = boot();
    cpu.setInputs({ left: true, up: true });
    frames(1);
    cpu.setInputs({ left: false, up: false });
    frames(7);
    expect(headXY()).toEqual([16, 15]);
    frames(8);
    expect(headXY()).toEqual([15, 15]);
  });

  it('never faults under random steering', () => {
    const { cpu, frames } = boot();
    let seed = 3;
    const rand = () => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff);
    for (let f = 0; f < 3000; f++) {
      if (f % 5 === 0) {
        const k = Math.floor(rand() * 6);
        cpu.setInputs({ left: k === 0, right: k === 1, up: k === 2, down: k === 3, action: k === 4 });
      }
      frames(1);
    }
  });
});
