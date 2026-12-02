import { describe, expect, it } from 'vitest';
import bouncingBall from '../../docs/bouncing-ball.asm?raw';
import { assemble } from '../core/assembler';
import { SubleqCPU } from '../core/cpu';

describe('Ask AI bouncing ball example', () => {
  it.each([4096, 65536])('draws a single bouncing pixel at RAM size %i', (memSize) => {
    const program = assemble(bouncingBall, memSize);
    expect(program.errors).toEqual([]);
    const cpu = new SubleqCPU({ memSize });
    cpu.loadProgram(program.words, true);
    const display = cpu.mem.subarray(cpu.layout.vramBase, cpu.layout.vramBase + 1024);
    let x = 4;
    let y = 6;
    let dx = 1;
    let dy = 1;
    for (let i = 0; i < 100; i++) {
      expect(cpu.runSlice(1000).outcome, cpu.fault?.message).toBe('VBLANK');
      const offset = y * 32 + x;
      expect(display[offset]).toBe(7);
      expect(display.filter((pixel) => pixel !== 0)).toHaveLength(1);
      if (x === 0 || x === 31) dx = -dx;
      if (y === 0 || y === 31) dy = -dy;
      x += dx;
      y += dy;
    }
  });
});
