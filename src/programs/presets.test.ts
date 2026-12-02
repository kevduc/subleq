import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS, memSizeForProgram, smallestMemSizeFor } from './presets';

describe('Built-in SUBLEQ .asm Presets & Breakout Simulation', () => {
  it('assembles all 5 built-in .asm programs cleanly across 4K, 64K, and 256K memory sizes', () => {
    for (const memSize of [4096, 65536, 262144]) {
      for (const prog of BUILTIN_PROGRAMS.filter((p) => smallestMemSizeFor(p) <= memSize)) {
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

    // ...then the ball rests on the paddle (no blinking) until Action serves it
    const sym = (name: string) => cpu.mem[asm.symbols.get(name)!];
    for (let f = 0; f < 60; f++) {
      expect(cpu.runSlice(200_000).outcome).toBe('VBLANK');
      expect(sym('ball_y')).toBe(28);
      expect(sym('ball_x')).toBe(sym('paddle_x') + 2);
      expect(cpu.mem[vram + 28 * 32 + sym('ball_x')]).toBe(10);
    }
    expect(brickPixels()).toBe(128);

    // The paddle moves with the ball riding on it
    const paddleXAddr = asm.symbols.get('paddle_x')!;
    const startPaddleX = cpu.mem[paddleXAddr];
    cpu.setInputs({ left: true, right: false });
    for (let f = 0; f < 5; f++) {
      expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
    }
    expect(cpu.mem[paddleXAddr]).toBe(startPaddleX - 5);
    expect(sym('ball_x')).toBe(startPaddleX - 5 + 2);

    cpu.setInputs({ left: false, right: true });
    for (let f = 0; f < 8; f++) {
      expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
    }
    expect(cpu.mem[paddleXAddr]).toBe(startPaddleX + 3);
    expect(sym('ball_y')).toBe(28);
    cpu.setInputs({ left: false, right: false });

    // A fresh Action press serves the ball; it then leaves the paddle
    cpu.setInputs({ action: true });
    cpu.runSlice(100_000);
    cpu.setInputs({ action: false });
    for (let f = 0; f < 6; f++) cpu.runSlice(100_000);
    expect(sym('ball_y')).toBeLessThan(28);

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

    const melody: number[] = [];
    const listen = () => {
      const note = sym('SND2_NOTE');
      if (sym('SND2_VOL') > 0 && melody[melody.length - 1] !== note) melody.push(note);
    };

    // Track the ball to break some bricks (tapping Action serves it), then stop so all lives are lost
    let frame = 0;
    for (; frame < 400; frame++) {
      cpu.setInputs({
        left: sym('ball_x') < sym('paddle_x') + 2,
        right: sym('ball_x') > sym('paddle_x') + 3,
        action: frame % 2 === 0,
      });
      expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
    }
    expect(32 - sym('bricks_left')).toBeGreaterThan(0);
    cpu.setInputs({ left: false, right: false, action: false });
    const row = (y: number) => Array.from(cpu.mem.slice(vram + y * 32, vram + y * 32 + 32));
    let sawCrimsonPaddle = false;
    for (; frame < 4000 && sym('lives') > 0; frame++) {
      cpu.setInputs({ left: sym('paddle_x') > 0, right: false, action: frame % 2 === 0 });
      expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
      // Death animation: the paddle flashes crimson
      if (row(29).filter((c) => c === 8).length === 6) sawCrimsonPaddle = true;
    }
    expect(sawCrimsonPaddle).toBe(true);
    expect(sym('lives')).toBe(0);
    cpu.setInputs({ left: false, right: false, action: false });

    // Game over: a plum curtain rises from the bottom, one row per frame, the game-over
    // jingle plays, and GAME / OVER is written in the middle, blinking, ending white
    let sawPartialCurtain = false;
    const textColors = new Set<number>();
    for (let f = 0; f < 150; f++) {
      cpu.runSlice(100_000);
      listen();
      if (row(31).every((c) => c === 2) && !row(2).every((c) => c === 2)) sawPartialCurtain = true;
      textColors.add(cpu.mem[vram + 10 * 32 + 8]); // top-left pixel of the G
    }
    expect(sawPartialCurtain).toBe(true);
    expect(melody).toEqual(expect.arrayContaining([55, 54, 53, 52]));
    expect(melody.indexOf(55)).toBeLessThan(melody.indexOf(52));
    expect(textColors).toContain(7);
    expect(textColors).toContain(8);
    for (const y of [2, 9, 15, 16, 22, 31]) expect(row(y).every((c) => c === 2)).toBe(true);
    const GAME_OVER = [
      '111.111.101.111', '100.101.111.100', '101.111.111.110', '101.101.101.100', '111.101.101.111',
      '...............', '...............',
      '111.101.111.110', '101.101.100.101', '101.101.110.110', '101.101.100.101', '111.010.111.101',
    ];
    GAME_OVER.forEach((bits, i) => {
      const y = 10 + i;
      const drawn = row(y).slice(8, 23).map((c) => (c === 7 ? '1' : c === 2 ? '.' : '?')).join('');
      expect(drawn, `row ${y}`).toBe(bits.replace(/0/g, '.'));
      expect(row(y).slice(0, 8).every((c) => c === 2) && row(y).slice(23).every((c) => c === 2)).toBe(true);
    });

    // The YOU / WIN message uses the same 12-row bitmap format
    const winRows = Array.from({ length: 12 }, (_, i) => cpu.mem[asm.symbols.get('msg_youwin')! + i]);
    const toBits = (v: number) => v.toString(2).padStart(15, '0').replace(/0/g, '.');
    expect(winRows.map(toBits)).toEqual([
      '..101.111.101..', '..101.101.101..', '..010.101.101..', '..010.101.101..', '..010.111.111..',
      '...............', '...............',
      '..101.111.110..', '..101.010.101..', '..111.010.101..', '..111.010.101..', '..101.111.101..',
    ].map((r) => r.replace(/0/g, '.')));

    const scorePips = sym('score_x') - 4;
    expect(scorePips).toBeGreaterThan(0);
    // Score pips on Row 0 survive the whole game over sequence
    for (let x = 4; x < 4 + scorePips; x++) expect(cpu.mem[vram + x]).toBe(12);
    expect(sym('best_x')).toBe(sym('score_x'));

    // Restart: best score drawn as navy shadow pips, fresh score starts on top
    for (let f = 0; f < 40; f++) cpu.runSlice(100_000);
    cpu.setInputs({ action: true });
    cpu.runSlice(100_000);
    cpu.setInputs({ action: false });
    for (let f = 0; f < 90; f++) cpu.runSlice(100_000);
    expect(sym('lives')).toBe(3);
    expect(sym('stuck')).toBe(1); // new game: ball waits on the paddle again
    const newPips = sym('score_x') - 4;
    for (let x = 4 + newPips; x < 4 + scorePips; x++) expect(cpu.mem[vram + x]).toBe(5);
    expect(cpu.mem[vram + 4 + scorePips]).toBe(0);
  });

  it('Breakout plays sound effects: intro theme, paddle/brick blips, a low tone and a ready tune on a lost life', () => {
    const breakout = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:breakout')!;
    const asm = assemble(breakout.source, 65536);
    const cpu = new SubleqCPU({ memSize: 65536 });
    cpu.loadProgram(asm.words, true);
    const reg = (name: string) => cpu.mem[asm.symbols.get(name)!];
    const sym = (name: string) => cpu.mem[asm.symbols.get(name)!];
    const heard = new Set<string>();
    const listen = () => {
      for (const ch of [0, 1, 2]) {
        if (reg(`SND${ch}_VOL`) > 0) heard.add(`${ch}:${reg(`SND${ch}_NOTE`)}`);
      }
    };
    // Intro theme plays while the bricks drop in (melody on SND2, bass on SND0)
    for (let f = 0; f < 80; f++) {
      cpu.runSlice(100_000);
      listen();
    }
    expect(heard).toContain('2:52'); // intro melody C5
    expect(heard).toContain('2:64'); // intro melody C6
    expect(heard).toContain('0:28'); // intro bass C3
    heard.clear();
    // Track the ball for a while (Action taps serve it): paddle and brick blips...
    for (let f = 0; f < 400; f++) {
      cpu.setInputs({
        left: sym('ball_x') < sym('paddle_x') + 2,
        right: sym('ball_x') > sym('paddle_x') + 3,
        action: f % 2 === 0,
      });
      expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
      listen();
    }
    // ...then let a ball through
    const lives = sym('lives');
    for (let f = 0; f < 2000 && sym('lives') === lives; f++) {
      cpu.setInputs({ left: sym('paddle_x') > 0, right: false, action: false });
      cpu.runSlice(100_000);
      listen();
    }
    for (let f = 0; f < 60; f++) {
      cpu.runSlice(100_000);
      listen();
    }
    expect(heard).toContain('0:52'); // paddle
    expect(heard).toContain('0:64'); // brick
    expect(heard).toContain('2:28'); // life lost
    expect(heard).toContain('2:59'); // ready tune after respawn
    // and the ball waits on the paddle again until served
    expect(sym('stuck')).toBe(1);
  });

  it('Breakout: winning fills the whole score bar and shows YOU WIN', () => {
    const breakout = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:breakout')!;
    const asm = assemble(breakout.source, 65536);
    const cpu = new SubleqCPU({ memSize: 65536 });
    cpu.loadProgram(asm.words, true);
    for (let f = 0; f < 30; f++) cpu.runSlice(100_000);
    cpu.pc = asm.symbols.get('win_screen')!; // as if the last brick just broke
    for (let f = 0; f < 150; f++) cpu.runSlice(100_000);
    const v = cpu.layout.vramBase;
    expect(Array.from(cpu.mem.slice(v + 4, v + 32)).every((c) => c === 12)).toBe(true);
    expect(cpu.mem[v + 10 * 32 + 10]).toBe(10); // top-left of the Y in YOU (yellow)
    expect(cpu.mem[asm.symbols.get('best_x')!]).toBe(32);
  });

  it('Breakout cheat: Left Right Left Right Up Up + Space while serving lets the bot win', () => {
    const breakout = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:breakout')!;
    const asm = assemble(breakout.source, 65536);
    const play = (code: Array<'left' | 'right' | 'up' | 'down'>) => {
      const cpu = new SubleqCPU({ memSize: 65536 });
      cpu.loadProgram(asm.words, true);
      const sym = (name: string) => cpu.mem[asm.symbols.get(name)!];
      for (let f = 0; f < 30; f++) cpu.runSlice(100_000); // intro
      for (const key of [...code, 'action'] as const) {
        cpu.setInputs({ [key]: true });
        cpu.runSlice(100_000);
        cpu.setInputs({ [key]: false });
        cpu.runSlice(100_000);
      }
      return { cpu, sym };
    };

    const wrong = play(['left', 'right', 'right', 'left', 'up', 'up']);
    expect(wrong.sym('bot')).toBe(0);

    const combo = ['left', 'right', 'left', 'right', 'up', 'up'] as const;
    const takeover = play([...combo]);
    const paddle = takeover.sym('paddle_x');
    const bricks = takeover.sym('bricks_left');
    takeover.cpu.mem[asm.symbols.get('AUTOPLAY_STATE')!] = 2;
    takeover.cpu.setInputs({ right: true });
    expect(takeover.cpu.runSlice(100_000).outcome).toBe('VBLANK');
    expect(takeover.sym('bot')).toBe(0);
    expect(takeover.sym('paddle_x')).toBe(paddle + 1);
    expect(takeover.sym('bricks_left')).toBe(bricks);

    const { cpu, sym } = play([...combo]);
    expect(sym('bot')).toBe(1);
    let frames = 0;
    while (sym('bricks_left') > 0 && frames < 20_000) {
      expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
      frames++;
    }
    expect(sym('bricks_left')).toBe(0);
    expect(sym('lives')).toBe(3); // never missed
    // ...and the game actually ends: YOU WIN with a full score bar
    for (let f = 0; f < 150; f++) cpu.runSlice(100_000);
    const v = cpu.layout.vramBase;
    expect(Array.from(cpu.mem.slice(v + 4, v + 32)).every((c) => c === 12)).toBe(true);
    expect(cpu.mem[v + 10 * 32 + 10]).toBe(10); // Y of YOU
  });

  it('loading a ROM only ever raises the memory size to its minimum', () => {
    const breakout = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:breakout')!;
    expect(breakout.minMemSize).toBeGreaterThan(4096);
    expect(assemble(breakout.source, 4096).ok).toBe(false);
    expect(assemble(breakout.source, breakout.minMemSize!).ok).toBe(true);
    expect(memSizeForProgram(breakout, 4096)).toBe(breakout.minMemSize);
    expect(memSizeForProgram(breakout, 65536)).toBe(65536);
    const plasma = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:palette')!;
    expect(memSizeForProgram(plasma, 4096)).toBe(4096);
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
      for (const memSize of [smallestMemSizeFor(prog), 65536]) {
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
});
