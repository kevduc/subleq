import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS } from './presets';

const rover = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:circuit-rover')!;

// Game states (see circuitRover.asm)
const BUILD = 0;
const READY = 1;
const PLAY = 2;
const DYING = 3;
const WIN = 4;
const OVER = 5;

// Drone record layout: pos, dp, under, colour, kind, tick, period, scared, home
const RS = 9;
const POS = 0;
const UNDER = 2;
const PERIOD = 6;
const SC = 7;
const HOME = 8;

const CYAN = 12;
const WALL_MIN = 16;
const DOT = 5;
const EMERALD = 3;
const HERO_START = { x: 15, y: 26 };
const POWER_CELLS = [
  [1, 2],
  [30, 2],
  [1, 22],
  [30, 22],
];

function boot(memSize = 65536) {
  const asm = assemble(rover.source, memSize);
  expect(asm.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize });
  cpu.loadProgram(asm.words, true);
  const vram = cpu.layout.vramBase;
  const addr = (name: string) => {
    const a = asm.symbols.get(name);
    if (a === undefined) throw new Error(`missing symbol ${name}`);
    return a;
  };
  const sym = (name: string) => cpu.mem[addr(name)];
  const setSym = (name: string, v: number) => {
    cpu.mem[addr(name)] = v;
  };
  const cell = (x: number, y: number) => cpu.mem[vram + y * 32 + x];
  const at = (x: number, y: number) => vram + y * 32 + x;
  const frame = () => {
    const res = cpu.runSlice(100_000);
    expect(res.outcome).toBe('VBLANK');
    expect(cpu.fault).toBeNull();
  };
  const run = (n: number) => {
    for (let i = 0; i < n; i++) frame();
  };
  const runUntil = (pred: () => boolean, max = 600) => {
    for (let i = 0; i < max; i++) {
      if (pred()) return i;
      frame();
    }
    throw new Error('condition not reached');
  };
  const drone = (i: number, field: number) => cpu.mem[addr('ch_tab') + i * RS + field];
  const setDrone = (i: number, field: number, v: number) => {
    cpu.mem[addr('ch_tab') + i * RS + field] = v;
  };
  /** Stop the drones from moving (they still collide and get drawn). */
  const freezeDrones = () => {
    for (let i = 0; i < 3; i++) setDrone(i, PERIOD, 1_000_000);
  };
  /** Move drone i to `pos`, keeping VRAM consistent (restore the cell it covered). */
  const teleport = (i: number, pos: number) => {
    cpu.mem[drone(i, POS)] = drone(i, UNDER);
    setDrone(i, POS, pos);
    setDrone(i, UNDER, cpu.mem[pos]);
  };
  const heroXY = () => {
    const p = sym('hpos') - vram;
    return { x: p % 32, y: Math.floor(p / 32) };
  };
  return { asm, cpu, vram, sym, setSym, cell, at, frame, run, runUntil, drone, setDrone, freezeDrones, teleport, heroXY };
}

/** Boot and run until the first round is live, with frozen drones. */
function bootToPlay() {
  const g = boot();
  g.runUntil(() => g.sym('state') === PLAY);
  g.freezeDrones();
  return g;
}

describe('Circuit Rover ROM', () => {
  it('assembles at 4K, 64K and 256K and fits comfortably in 4K program RAM', () => {
    for (const memSize of [4096, 65536, 262144]) {
      const asm = assemble(rover.source, memSize);
      expect(asm.errors, `@${memSize}`).toEqual([]);
      expect(asm.words.length).toBeLessThan(3056);
    }
  });

  it('builds the symmetric maze row by row, then blinks the rover before the round', () => {
    const g = boot();
    g.run(3);
    expect(g.sym('state')).toBe(BUILD);
    // Bottom rows are not drawn yet while the maze materializes
    expect(g.cell(0, 31)).toBe(0);
    g.runUntil(() => g.sym('state') === READY);

    let walls = 0;
    let open = 0;
    for (let y = 1; y < 32; y++) {
      for (let x = 0; x < 32; x++) {
        const v = g.cell(x, y);
        if (v >= WALL_MIN) walls++;
        else open++;
        // Left/right mirror symmetry of the wall layout
        expect(v >= WALL_MIN, `(${x},${y})`).toBe(g.cell(31 - x, y) >= WALL_MIN);
      }
    }
    expect(walls).toBe(666);
    expect(open).toBe(326);
    // Closed border
    for (let i = 0; i < 32; i++) {
      expect(g.cell(i, 1)).toBeGreaterThanOrEqual(WALL_MIN);
      expect(g.cell(i, 31)).toBeGreaterThanOrEqual(WALL_MIN);
      expect(g.cell(0, i + (i === 0 ? 1 : 0))).toBeGreaterThanOrEqual(WALL_MIN);
    }
    // Every open cell is a spark except the rover start; 4 overcharge cells
    expect(g.sym('dots_left')).toBe(325);
    for (const [x, y] of POWER_CELLS) expect([6, 7]).toContain(g.cell(x, y));
    // HUD: 3 cyan life pips
    expect([g.cell(1, 0), g.cell(3, 0), g.cell(5, 0)]).toEqual([CYAN, CYAN, CYAN]);
    // Drones drawn at their docks
    expect(g.cell(14, 14)).toBe(8);
    expect(g.cell(17, 14)).toBe(9);
    expect(g.cell(16, 14)).toBe(14);

    // The rover blinks cyan/white at its start cell
    const seen = new Set<number>();
    for (let f = 0; f < 40; f++) {
      g.frame();
      seen.add(g.cell(HERO_START.x, HERO_START.y));
    }
    expect(seen).toEqual(new Set([CYAN, 7]));
  });

  it('rolls forward, eats sparks, and stops at a wall', () => {
    const g = bootToPlay();
    expect(g.heroXY()).toEqual(HERO_START);
    const dots0 = g.sym('dots_left');
    expect(g.cell(14, 26)).toBe(DOT);
    g.run(80);
    // Heading left from x=15, the corridor ends at x=13
    expect(g.heroXY()).toEqual({ x: 13, y: 26 });
    expect(g.sym('score')).toBe(2);
    expect(g.sym('dots_left')).toBe(dots0 - 2);
    expect(g.cell(14, 26)).toBe(0);
    expect(g.cell(13, 26)).toBe(CYAN);
    g.run(30);
    expect(g.heroXY()).toEqual({ x: 13, y: 26 });
    expect(g.sym('score')).toBe(2);
  });

  it('buffers a turn until the corridor allows it, then keeps rolling', () => {
    const g = bootToPlay();
    // Tap Down for one frame at x=15: the wall below delays the turn until x=13
    g.cpu.setInputs({ down: true });
    g.frame();
    g.cpu.setInputs({ down: false });
    g.run(5);
    expect(g.heroXY().y).toBe(26);
    g.run(80);
    expect(g.heroXY()).toEqual({ x: 13, y: 30 });
    expect(g.sym('hdp')).toBe(32);
    // Tap Right: rolls along the bottom trace to the right wall
    const score = g.sym('score');
    g.cpu.setInputs({ right: true });
    g.frame();
    g.cpu.setInputs({ right: false });
    g.run(6 * 20);
    expect(g.heroXY()).toEqual({ x: 30, y: 30 });
    expect(g.sym('score')).toBe(score + 17);
    // Up: climbs the right edge
    g.cpu.setInputs({ up: true });
    g.run(6 * 3);
    g.cpu.setInputs({ up: false });
    expect(g.heroXY().x).toBe(30);
    expect(g.heroXY().y).toBeLessThan(30);
  });

  it('plays a short tick on the sound chip when a spark is eaten', () => {
    const g = bootToPlay();
    const note = g.asm.symbols.get('SND0_NOTE')!;
    g.runUntil(() => g.sym('score') === 1);
    expect(g.cpu.mem[note]).toBe(64);
  });

  it('Space pauses and resumes', () => {
    const g = bootToPlay();
    g.cpu.setInputs({ action: true });
    g.frame();
    g.cpu.setInputs({ action: false });
    const p = g.sym('hpos');
    g.run(60);
    expect(g.sym('hpos')).toBe(p);
    g.cpu.setInputs({ action: true });
    g.frame();
    g.cpu.setInputs({ action: false });
    g.run(20);
    expect(g.sym('hpos')).not.toBe(p);
  });

  it('a drone touching the rover costs a life, with a crimson flash and respawn', () => {
    const g = bootToPlay();
    g.teleport(0, g.sym('hpos'));
    g.frame();
    expect(g.sym('state')).toBe(DYING);
    let sawCrimson = false;
    const lives = g.runUntil(() => {
      if (g.cell(HERO_START.x, HERO_START.y) === 8) sawCrimson = true;
      return g.sym('state') !== DYING;
    });
    expect(lives).toBeGreaterThan(30);
    expect(sawCrimson).toBe(true);
    expect(g.sym('lives')).toBe(2);
    expect(g.cell(5, 0)).toBe(0);
    expect(g.cell(3, 0)).toBe(CYAN);
    expect(g.sym('state')).toBe(READY);
    // Drones back at their docks
    expect(g.drone(0, POS)).toBe(g.drone(0, HOME));
  });

  it('an overcharge cell makes the drones vulnerable, and ramming one scores a bonus', () => {
    const g = bootToPlay();
    // Put an overcharge cell right in front of the rover
    g.cpu.mem[g.at(14, 26)] = 7;
    g.runUntil(() => g.heroXY().x === 14);
    expect(g.sym('scared_t')).toBeGreaterThan(300);
    for (let i = 0; i < 3; i++) expect(g.drone(i, SC)).toBe(1);
    expect(g.sym('score')).toBe(5);
    g.frame();
    expect(g.cpu.mem[g.drone(0, POS)]).toBe(EMERALD);

    // Ram drone 1
    g.teleport(1, g.sym('hpos'));
    g.frame();
    expect(g.sym('state')).toBe(PLAY);
    expect(g.sym('lives')).toBe(3);
    expect(g.sym('score')).toBe(25);
    expect(g.drone(1, POS)).toBe(g.drone(1, HOME));
    expect(g.drone(1, SC)).toBe(0);
    // HUD score bar: one pip per 20 points
    expect(g.cell(8, 0)).toBe(10);
    expect(g.cell(9, 0)).toBe(0);

    // Overcharge wears off
    g.runUntil(() => g.sym('scared_t') === 0, 500);
    for (let i = 0; i < 3; i++) expect(g.drone(i, SC)).toBe(0);
  });

  it('clearing the last spark wins: walls flash and a fresh board is built', () => {
    const g = bootToPlay();
    g.setSym('dots_left', 1);
    g.runUntil(() => g.sym('state') === WIN);
    let sawWhiteWalls = false;
    g.runUntil(() => {
      if ((g.cell(0, 1) & 15) === 7) sawWhiteWalls = true;
      return g.sym('state') === BUILD;
    });
    expect(sawWhiteWalls).toBe(true);
    g.runUntil(() => g.sym('state') === READY);
    expect(g.sym('dots_left')).toBe(325);
    expect(g.sym('score')).toBe(1);
    expect(g.cell(14, 26)).toBe(DOT);
  });

  it('game over turns the maze crimson, then Space restarts a fresh game', () => {
    const g = bootToPlay();
    g.setSym('lives', 1);
    g.teleport(2, g.sym('hpos'));
    g.runUntil(() => g.sym('state') === OVER);
    expect(g.sym('lives')).toBe(0);
    g.run(20);
    let colours = new Set<number>();
    for (let f = 0; f < 20; f++) {
      g.frame();
      colours.add(g.cell(0, 1) & 15);
    }
    expect(colours).toEqual(new Set([8, 2]));
    // Space is ignored for a moment, then restarts
    g.cpu.setInputs({ action: true });
    g.frame();
    g.cpu.setInputs({ action: false });
    g.frame();
    expect(g.sym('state')).toBe(OVER);
    g.run(60);
    g.cpu.setInputs({ action: true });
    g.frame();
    g.cpu.setInputs({ action: false });
    g.run(2);
    expect(g.sym('state')).toBe(BUILD);
    expect(g.sym('lives')).toBe(3);
    expect(g.sym('score')).toBe(0);
    g.runUntil(() => g.sym('state') === PLAY);
    colours = new Set<number>();
    for (let y = 1; y < 32; y++) for (let x = 0; x < 32; x++) if (g.cell(x, y) >= WALL_MIN) colours.add(g.cell(x, y) & 15);
    expect(colours).toEqual(new Set([13]));
  });

  it('drones chase the rover and never enter walls; no faults under random play at 4K', () => {
    const g = (() => {
      const asm = assemble(rover.source, 4096);
      const cpu = new SubleqCPU({ memSize: 4096 });
      cpu.loadProgram(asm.words, true);
      return { asm, cpu };
    })();
    const { asm, cpu } = g;
    const vram = cpu.layout.vramBase;
    const sym = (n: string) => cpu.mem[asm.symbols.get(n)!];
    const chTab = asm.symbols.get('ch_tab')!;
    // Build the wall map once the maze is up
    for (let f = 0; f < 200 && sym('state') !== READY; f++) cpu.runSlice(100_000);
    const wall = new Set<number>();
    for (let a = vram + 32; a < vram + 1024; a++) if (cpu.mem[a] >= WALL_MIN) wall.add(a);
    expect(wall.size).toBe(666);

    let seed = 7;
    const rand = () => {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff;
    };
    let deaths = 0;
    let prevLives = sym('lives');
    let maxExec = 0;
    for (let f = 0; f < 6000; f++) {
      if (f % 20 === 0) {
        const r = rand();
        cpu.setInputs({ left: r < 0.25, right: r >= 0.25 && r < 0.5, up: r >= 0.5 && r < 0.75, down: r >= 0.75, action: rand() < 0.03 });
      }
      const res = cpu.runSlice(100_000);
      expect(res.outcome, `frame ${f}`).toBe('VBLANK');
      maxExec = Math.max(maxExec, res.executed);
      const st = sym('state');
      if (st === PLAY || st === READY || st === DYING) {
        for (let i = 0; i < 3; i++) expect(wall.has(cpu.mem[chTab + i * RS + POS]), `drone ${i} frame ${f}`).toBe(false);
        expect(wall.has(sym('hpos'))).toBe(false);
      }
      if (sym('lives') < prevLives) deaths++;
      prevLives = sym('lives');
    }
    // The drones actually catch a wandering rover
    expect(deaths).toBeGreaterThan(0);
    expect(maxExec).toBeLessThan(60_000);
  }, 60_000);
});
