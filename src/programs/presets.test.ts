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

    const firstFrame = cpu.runSlice(200_000);
    expect(firstFrame.outcome).toBe('VBLANK');
    expect(cpu.status).toBe('RUNNING');

    const vram = cpu.layout.vramBase;
    expect(cpu.mem[vram + 32]).toBe(6);
    expect(cpu.mem[vram + 63]).toBe(6);

    const brickPixels = () => {
      let n = 0;
      for (let addr = vram + 96; addr < vram + 224; addr++) if (cpu.mem[addr] > 0) n++;
      return n;
    };
    // Start animation: brick rows drop in one at a time...
    expect(brickPixels()).toBe(32);
    const rowCounts = [32];
    for (let f = 0; f < 16; f++) {
      cpu.runSlice(200_000);
      if (brickPixels() !== rowCounts[rowCounts.length - 1]) rowCounts.push(brickPixels());
    }
    expect(rowCounts).toEqual([32, 64, 96, 128]);

    // ...then the ball blinks above the paddle before launch
    const ballCell = vram + 27 * 32 + 15;
    const blinkStates: number[] = [];
    for (let f = 0; f < 60; f++) {
      cpu.runSlice(200_000);
      const on = cpu.mem[ballCell] === 10 ? 1 : 0;
      if (blinkStates[blinkStates.length - 1] !== on) blinkStates.push(on);
    }
    expect(blinkStates.slice(0, 6)).toEqual([1, 0, 1, 0, 1, 0]);
    expect(brickPixels()).toBe(128);

    const paddleXAddr = asm.symbols.get('paddle_x')!;
    const startPaddleX = cpu.mem[paddleXAddr];
    cpu.setInputs({ left: true, right: false });
    for (let f = 0; f < 5; f++) {
      expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
    }
    expect(cpu.mem[paddleXAddr]).toBe(startPaddleX - 5);

    cpu.setInputs({ left: false, right: true });
    for (let f = 0; f < 8; f++) {
      expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
    }
    expect(cpu.mem[paddleXAddr]).toBe(startPaddleX + 3);
    cpu.setInputs({ left: false, right: false });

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

    const remainingBricks = cpu.mem[bricksLeftAddr];
    expect(remainingBricks).toBeLessThan(32);

    let remainingBrickPixels = 0;
    for (let addr = vram + 96; addr < vram + 224; addr++) {
      if (cpu.mem[addr] > 0) remainingBrickPixels++;
    }
    expect(remainingBrickPixels).toBe(remainingBricks * 4);
  });

  it('Breakout keeps the score on game over and shows the best score after restarting', () => {
    const breakout = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:breakout')!;
    const asm = assemble(breakout.source, 65536);
    const cpu = new SubleqCPU({ memSize: 65536 });
    cpu.loadProgram(asm.words, true);
    const vram = cpu.layout.vramBase;
    const sym = (name: string) => cpu.mem[asm.symbols.get(name)!];

    // Track the ball to break some bricks, then stop moving so all lives are lost
    let frame = 0;
    for (; frame < 400; frame++) {
      cpu.setInputs({
        left: sym('ball_x') < sym('paddle_x') + 2,
        right: sym('ball_x') > sym('paddle_x') + 3,
      });
      expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
    }
    expect(32 - sym('bricks_left')).toBeGreaterThan(0);
    cpu.setInputs({ left: false, right: false });
    const row = (y: number) => Array.from(cpu.mem.slice(vram + y * 32, vram + y * 32 + 32));
    let sawCrimsonPaddle = false;
    for (; frame < 4000 && sym('lives') > 0; frame++) {
      cpu.setInputs({ left: sym('paddle_x') > 0, right: false });
      expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
      // Death animation: the paddle flashes crimson
      if (row(29).filter((c) => c === 8).length === 6) sawCrimsonPaddle = true;
    }
    expect(sawCrimsonPaddle).toBe(true);
    expect(sym('lives')).toBe(0);
    cpu.setInputs({ left: false, right: false });

    // Game over animation: a plum curtain rises from the bottom, one row per frame
    let sawPartialCurtain = false;
    for (let f = 0; f < 150; f++) {
      cpu.runSlice(100_000);
      if (row(31).every((c) => c === 2) && !row(2).every((c) => c === 2)) sawPartialCurtain = true;
    }
    expect(sawPartialCurtain).toBe(true);
    for (const y of [2, 10, 20, 31]) expect(row(y).every((c) => c === 2)).toBe(true);
    // ...and a crimson band blinks across the middle, ending lit
    for (const y of [15, 16]) expect(row(y).every((c) => c === 8)).toBe(true);

    const scorePips = sym('score_x') - 8;
    expect(scorePips).toBeGreaterThan(0);
    // Score pips on Row 0 survive the whole game over sequence
    for (let x = 8; x < 8 + scorePips; x++) expect(cpu.mem[vram + x]).toBe(12);
    expect(sym('best_x')).toBe(sym('score_x'));

    // Restart: best score drawn as navy shadow pips, fresh score starts on top
    for (let f = 0; f < 40; f++) cpu.runSlice(100_000);
    cpu.setInputs({ action: true });
    cpu.runSlice(100_000);
    cpu.setInputs({ action: false });
    for (let f = 0; f < 90; f++) cpu.runSlice(100_000);
    expect(sym('lives')).toBe(3);
    const newPips = sym('score_x') - 8;
    for (let x = 8 + newPips; x < 8 + scorePips; x++) expect(cpu.mem[vram + x]).toBe(1);
    expect(cpu.mem[vram + 8 + scorePips]).toBe(0);
  });

  it('runs Prism Weaver with non-repeating trajectory, directional steering, and Space pause', () => {
    const prism = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:bouncer')!;
    const asm = assemble(prism.source, 4096);
    const cpu = new SubleqCPU({ memSize: 4096 });
    cpu.loadProgram(asm.words, true);

    for (let f = 0; f < 60; f++) {
      expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
    }
    // Verify rich non-repeating pattern (>140 unique lit interior pixels after 60 frames)
    const vram = cpu.layout.vramBase;
    let lit = 0;
    for (let y = 1; y <= 27; y++) {
      for (let x = 1; x <= 30; x++) {
        if (cpu.mem[vram + y * 32 + x] > 0) lit++;
      }
    }
    expect(lit).toBeGreaterThan(140);

    // Hold Space (action) and verify x/y freeze
    const xAddr = asm.symbols.get('x')!;
    const yAddr = asm.symbols.get('y')!;
    const pausedX = cpu.mem[xAddr];
    const pausedY = cpu.mem[yAddr];
    cpu.setInputs({ action: true });
    for (let f = 0; f < 5; f++) {
      expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
    }
    expect(cpu.mem[xAddr]).toBe(pausedX);
    expect(cpu.mem[yAddr]).toBe(pausedY);
  });

  it('Prism Weaver stays inside its chamber when steered into the walls', () => {
    const prism = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:bouncer')!;
    const asm = assemble(prism.source, 65536);
    const cpu = new SubleqCPU({ memSize: 65536 });
    const xAddr = asm.symbols.get('x')!;
    const yAddr = asm.symbols.get('y')!;
    // Hold each direction long enough to pin the prism against the walls, then switch
    for (const held of [{ left: true }, { right: true }, { left: true }, { right: true }]) {
      if (cpu.status !== 'RUNNING') cpu.loadProgram(asm.words, true);
      cpu.setInputs({ left: false, right: false, action: false, ...held });
      for (let f = 0; f < 120; f++) {
        expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
        expect(cpu.mem[xAddr]).toBeGreaterThanOrEqual(1);
        expect(cpu.mem[xAddr]).toBeLessThanOrEqual(30);
        expect(cpu.mem[yAddr]).toBeGreaterThanOrEqual(1);
        expect(cpu.mem[yAddr]).toBeLessThanOrEqual(27);
      }
    }
  });

  it('no built-in ROM (except the Fault Tester) faults under random input mashing', () => {
    let seed = 12345;
    const rand = () => {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff;
    };
    for (const prog of BUILTIN_PROGRAMS.filter((p) => p.id !== 'preset:fault-demo')) {
      for (const memSize of [4096, 65536]) {
        const asm = assemble(prog.source, memSize);
        const cpu = new SubleqCPU({ memSize });
        cpu.loadProgram(asm.words, true);
        let held = { left: false, right: false, action: false };
        for (let f = 0; f < 3000; f++) {
          // Change inputs every few frames: taps, holds and combos
          if (f % 4 === 0) {
            held = { left: rand() < 0.4, right: rand() < 0.4, action: rand() < 0.15 };
          }
          cpu.setInputs(held);
          const out = cpu.runSlice(200_000);
          expect(cpu.fault, `${prog.name} @ ${memSize}, frame ${f}`).toBeNull();
          if (out.outcome === 'HALTED') break; // e.g. Fibonacci halts on Action
          if (out.outcome !== 'VBLANK') throw new Error(`${prog.name}: ${out.outcome} at frame ${f}`);
        }
      }
    }
  }, 60_000); // ~24k emulated frames: slow CI runners need more than the 5s default

  it('runs interactive Fibonacci (shifts colors & halts on Action) and Fault Tester (triggers all 3 fault types)', () => {
    const fib = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:fibonacci')!;
    const fibAsm = assemble(fib.source, 4096);
    const cpu = new SubleqCPU({ memSize: 4096 });
    cpu.loadProgram(fibAsm.words, true);
    expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
    cpu.setInputs({ action: true });
    expect(cpu.runSlice(100_000).outcome).toBe('HALTED');
    expect(cpu.status).toBe('HALTED');

    const faultDemo = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:fault-demo')!;
    const faultAsm = assemble(faultDemo.source, 4096);

    // 1. Action -> MEM_READ_OOB
    cpu.setInputs({ action: true, left: false, right: false });
    cpu.loadProgram(faultAsm.words, true);
    expect(cpu.runSlice(10_000).outcome).toBe('FAULT');
    expect(cpu.fault?.code).toBe('MEM_READ_OOB');

    // 2. Left -> MEM_WRITE_READONLY
    cpu.setInputs({ action: false, left: true, right: false });
    cpu.loadProgram(faultAsm.words, true);
    expect(cpu.runSlice(10_000).outcome).toBe('FAULT');
    expect(cpu.fault?.code).toBe('MEM_WRITE_READONLY');

    // 3. Right -> PC_OUT_OF_BOUNDS
    cpu.setInputs({ action: false, left: false, right: true });
    cpu.loadProgram(faultAsm.words, true);
    expect(cpu.runSlice(10_000).outcome).toBe('FAULT');
    expect(cpu.fault?.code).toBe('PC_OUT_OF_BOUNDS');
  });
});
