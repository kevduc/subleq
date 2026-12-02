import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS } from './presets';

function boot() {
  const prog = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:bee-garden')!;
  const asm = assemble(prog.source, 4096);
  expect(asm.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize: 4096 });
  cpu.loadProgram(asm.words, true);
  cpu.runSlice(100_000);
  const v = cpu.layout.vramBase;
  const sym = (name: string) => cpu.mem[asm.symbols.get(name)!];
  const cells = () => Array.from(cpu.mem.slice(v + 32, v + 1024)); // below the score row
  const bee = () => 32 + cells().indexOf(10);
  const flower = () => 32 + cells().indexOf(14);
  const step = (key: 'left' | 'right' | 'up' | 'down') => {
    cpu.setInputs({ [key]: true });
    for (let f = 0; f < 4; f++) cpu.runSlice(100_000);
    cpu.setInputs({ [key]: false });
    cpu.runSlice(100_000);
  };
  const collectFlower = () => {
    const target = flower();
    const [tx, ty] = [target % 32, Math.floor(target / 32)];
    for (let guard = 0; guard < 64 && flower() === target; guard++) {
      const [bx, by] = [bee() % 32, Math.floor(bee() / 32)];
      step(bx < tx ? 'right' : bx > tx ? 'left' : by < ty ? 'down' : 'up');
    }
    expect(flower()).not.toBe(target);
  };
  return { cpu, v, sym, bee, flower, step, collectFlower };
}

describe('Bee Garden tutorial ROM', () => {
  it('draws the bee and one flower, and the arrows move the bee', () => {
    const { bee, flower, step } = boot();
    expect(bee()).toBe(16 * 32 + 15);
    expect(flower()).toBeGreaterThanOrEqual(32);
    step('right');
    expect(bee()).toBe(16 * 32 + 16);
    step('up');
    expect(bee()).toBe(15 * 32 + 16);
  });

  it('collecting a flower scores, chimes, and plants a new one', () => {
    const { cpu, v, sym, collectFlower } = boot();
    collectFlower();
    expect(sym('score')).toBe(1);
    expect(cpu.mem[v + 0]).toBe(11); // first score pip
    expect(sym('SND0_NOTE')).toBe(41);
  });

  it('uses all four random flower spots and keeps drawing inside the score row', () => {
    const { cpu, v, sym, flower, collectFlower } = boot();
    const spots = new Set([flower()]);
    for (let i = 0; i < 35; i++) {
      collectFlower();
      spots.add(flower());
    }
    expect(spots).toEqual(new Set([16 * 32 + 20, 10 * 32 + 20, 10 * 32 + 10, 22 * 32 + 10]));
    expect(sym('score')).toBe(32);
    expect(Array.from(cpu.mem.slice(v, v + 32))).toEqual(new Array(32).fill(11));
    expect(cpu.mem[v + 32]).toBe(0);
  });

  it('never faults under random input', () => {
    const { cpu } = boot();
    for (let f = 0; f < 2000; f++) {
      if (f % 6 === 0) {
        const k = ['left', 'right', 'up', 'down'][Math.floor(Math.random() * 4)];
        cpu.setInputs({ left: k === 'left', right: k === 'right', up: k === 'up', down: k === 'down' });
      }
      expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
    }
  });
});
