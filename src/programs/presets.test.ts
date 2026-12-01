import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS } from './presets';

describe('Built-in SUBLEQ .asm Presets & Breakout Simulation', () => {
  it('assembles all 5 built-in .asm programs cleanly across 4K, 64K, and 256K memory sizes', () => {
    for (const memSize of [4096, 65536, 262144]) {
      for (const prog of BUILTIN_PROGRAMS) {
        const res = assemble(prog.source, memSize);
        expect(res.errors, `${prog.name} @ ${memSize}`).toEqual([]);
        expect(res.ok).toBe(true);
        expect(res.words.length).toBeGreaterThan(0);
      }
    }
  });

  it('runs Breakout headlessly: renders bricks/paddle, moves paddle on input, breaks bricks, and never faults', () => {
    const breakout = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:breakout')!;
    const asm = assemble(breakout.source, 65536);
    expect(asm.ok).toBe(true);

    const cpu = new SubleqCPU({ memSize: 65536 });
    cpu.loadProgram(asm.words, true);

    // Run first frame (includes VRAM clear + wall + 32 bricks + paddle + ball draw + VBlank)
    const firstFrame = cpu.runSlice(200_000);
    expect(firstFrame.outcome).toBe('VBLANK');
    expect(cpu.status).toBe('RUNNING');

    const vram = cpu.layout.vramBase;
    // Verify top wall on Row 1 (color 6)
    expect(cpu.mem[vram + 32]).toBe(6);
    expect(cpu.mem[vram + 63]).toBe(6);

    // Verify 4 rows of bricks on Rows 3..6 are populated
    let initialBrickPixels = 0;
    for (let addr = vram + 96; addr < vram + 224; addr++) {
      if (cpu.mem[addr] > 0) initialBrickPixels++;
    }
    expect(initialBrickPixels).toBe(128); // 4 rows * 32 pixels

    // Hold LEFT for 5 frames and verify paddle_x moves left
    const paddleXAddr = asm.symbols.get('paddle_x')!;
    const startPaddleX = cpu.mem[paddleXAddr];
    cpu.setInputs({ left: true, right: false });
    for (let f = 0; f < 5; f++) {
      expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
    }
    expect(cpu.mem[paddleXAddr]).toBe(startPaddleX - 5);

    // Hold RIGHT for 8 frames and verify paddle_x moves right
    cpu.setInputs({ left: false, right: true });
    for (let f = 0; f < 8; f++) {
      expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
    }
    expect(cpu.mem[paddleXAddr]).toBe(startPaddleX + 3);
    cpu.setInputs({ left: false, right: false });

    // Simulate 300 frames with simple AI tracking ball_x so paddle catches & breaks multiple bricks!
    const ballXAddr = asm.symbols.get('ball_x')!;
    const bricksLeftAddr = asm.symbols.get('bricks_left')!;
    for (let f = 0; f < 300; f++) {
      const bx = cpu.mem[ballXAddr];
      const px = cpu.mem[paddleXAddr];
      cpu.setInputs({
        left: bx < px + 2,
        right: bx > px + 3,
      });
      const stepRes = cpu.runSlice(100_000);
      expect(stepRes.outcome).toBe('VBLANK');
      expect(cpu.fault).toBeNull();
    }

    // Multiple bricks must have been destroyed cleanly (4 pixels per brick)!
    const remainingBricks = cpu.mem[bricksLeftAddr];
    expect(remainingBricks).toBeLessThan(32);

    let remainingBrickPixels = 0;
    for (let addr = vram + 96; addr < vram + 224; addr++) {
      if (cpu.mem[addr] > 0) remainingBrickPixels++;
    }
    expect(remainingBrickPixels).toBe(remainingBricks * 4);
  });

  it('runs Fibonacci preset to clean HALT and Fault Demo to MEM_READ_OOB', () => {
    const fib = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:fibonacci')!;
    const fibAsm = assemble(fib.source, 4096);
    const cpu = new SubleqCPU({ memSize: 4096 });
    cpu.loadProgram(fibAsm.words, true);
    const res = cpu.runSlice(100_000);
    expect(res.outcome).toBe('HALTED');
    expect(cpu.status).toBe('HALTED');

    const faultDemo = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:fault-demo')!;
    const faultAsm = assemble(faultDemo.source, 4096);
    cpu.loadProgram(faultAsm.words, true);
    const faultRes = cpu.runSlice(10_000);
    expect(faultRes.outcome).toBe('FAULT');
    expect(cpu.fault?.code).toBe('MEM_READ_OOB');
    expect(cpu.fault?.badAddress).toBe(9999999);
  });
});
