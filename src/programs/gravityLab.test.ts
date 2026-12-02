import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { InputState, SubleqCPU } from '../core/cpu';
import gravityLab from './gravityLab.asm?raw';

function boot(memSize = 4096) {
  const asm = assemble(gravityLab, memSize);
  expect(asm.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize });
  cpu.loadProgram(asm.words, true);
  const read = (symbol: string) => cpu.mem[asm.symbols.get(symbol)!];
  const pixel = (x: number, y: number) => cpu.mem[cpu.layout.vramBase + y * 32 + x];
  const frame = (input: Partial<InputState> = {}) => {
    cpu.setInputs({ left: false, right: false, up: false, down: false, action: false, ...input });
    expect(cpu.runSlice(5000).outcome, cpu.fault?.message).toBe('VBLANK');
  };
  return { read, pixel, frame };
}

describe('Gravity Lab ROM', () => {
  it('applies gravity and uses different coefficients of restitution at the floor', () => {
    const { read, pixel, frame } = boot();
    frame();
    expect([pixel(4, 5), pixel(14, 5), pixel(24, 5)]).toEqual([9, 12, 11]);
    expect(read('soft_y')).toBe(82);
    for (let step = 1; step < 18; step++) frame();
    expect(read('soft_y')).toBe(422);
    expect(read('soft_v')).toBe(36);
    frame();
    expect(['soft', 'medium', 'spring'].map((ball) => read(`${ball}_y`))).toEqual([448, 448, 448]);
    expect(['soft', 'medium', 'spring'].map((ball) => read(`${ball}_v`))).toEqual([-9, -19, -28]);
    expect(read('SND0_NOTE')).toBe(57);
    frame();
    expect(read('soft_y')).toBeGreaterThan(read('medium_y'));
    expect(read('medium_y')).toBeGreaterThan(read('spring_y'));
    for (let step = 0; step < 220; step++) frame();
    expect(['soft', 'medium', 'spring'].map((ball) => read(`${ball}_y`))).toEqual([448, 448, 448]);
    expect(['soft', 'medium', 'spring'].map((ball) => read(`${ball}_v`))).toEqual([0, 0, 0]);
  });

  it('adjusts gravity, steers and reflects at the walls, and replays the experiment on Space', () => {
    const { read, pixel, frame } = boot(2048);
    frame();
    for (let step = 0; step < 24; step++) frame({ up: true });
    expect(read('gravity')).toBe(1);
    expect([27, 28, 29, 30].map((x) => pixel(x, 0))).toEqual([7, 0, 0, 0]);
    for (let step = 0; step < 60; step++) frame({ down: true });
    expect(read('gravity')).toBe(4);
    expect([27, 28, 29, 30].map((x) => pixel(x, 0))).toEqual([7, 7, 7, 7]);

    frame({ action: true });
    expect(read('x')).toBe(64);
    expect(read('soft_y')).toBe(84);
    frame({ action: true, right: true });
    expect(read('x')).toBe(72);
    for (let step = 0; step < 30 && read('x') !== 128; step++) frame({ right: true });
    expect(read('x')).toBe(128);
    expect(read('vx')).toBeLessThan(0);
    expect(pixel(10, 5)).toBe(5);
  });
});
