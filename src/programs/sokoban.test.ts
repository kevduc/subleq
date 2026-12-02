import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { SubleqCPU } from '../core/cpu';
import source from './sokoban.asm?raw';

// Tile codes used by the ROM (and the legend of the level sketches below):
// _ outside, # wall, - floor, . goal, $ crate, * crate on goal, @ keeper, + keeper on goal
const LEGEND = '_#-.$*@+';
const FLOOR = 2;
const GOAL = 3;
const CRATE = 4;
const CRATE_ON_GOAL = 5;

/** Copies of the ROM's 3x3 sprites (row-major palette indices), indexed by tile code. */
const SPRITES: number[][] = [
  [0, 0, 0, 0, 0, 0, 0, 0, 0], // outside
  [6, 6, 5, 6, 5, 5, 5, 5, 1], // wall
  [1, 1, 1, 1, 1, 1, 1, 1, 1], // floor
  [1, 2, 1, 2, 14, 2, 1, 2, 1], // goal
  [10, 9, 9, 9, 4, 9, 9, 9, 4], // crate
  [11, 3, 11, 3, 11, 3, 11, 3, 11], // crate on goal
  [1, 15, 1, 12, 12, 12, 12, 1, 12], // keeper on floor
  [2, 15, 2, 12, 14, 12, 12, 2, 12], // keeper on goal
];
const LIME = 11;
const YELLOW = 10;
const SLATE = 5;

interface Level {
  rows: string[];
  /** A known solution (L/R/U/D, one tile per letter), found with a push-optimal BFS solver. */
  solution: string;
}

const LEVELS: Level[] = [
  {
    rows: [
      '__________',
      '__________',
      '__________',
      '__######__',
      '__#----#__',
      '__#@$-.#__',
      '__#----#__',
      '__######__',
      '__________',
      '__________',
    ],
    solution: 'RR',
  },
  {
    rows: [
      '__________',
      '__________',
      '_########_',
      '_#---#--#_',
      '_#-$-$--#_',
      '_#@-#-..#_',
      '_#---#--#_',
      '_########_',
      '__________',
      '__________',
    ],
    solution: 'UURRDRDRRUULDLLULLDRRRRURD',
  },
  {
    rows: [
      '__________',
      '_#######__',
      '_#-----#__',
      '_#-$#$-#__',
      '_#-.@.-#__',
      '_#-$#$-#__',
      '_#-.-.-#__',
      '_#######__',
      '__________',
      '__________',
    ],
    solution: 'LDLUUURDURRRDDLDRUUULD',
  },
  {
    rows: [
      '__________',
      '__######__',
      '__#.---#__',
      '__#.##-##_',
      '__#-$---#_',
      '__#-#$#-#_',
      '__#--@--#_',
      '__###---#_',
      '____#####_',
      '__________',
    ],
    solution: 'RRUULLLRRRDDLLLLUUUDDDRRUDRRUULLLRDDLLUU',
  },
  {
    rows: [
      '__________',
      '__#####___',
      '__#@--###_',
      '__#-$$--#_',
      '__##-#--#_',
      '__#-.#-.#_',
      '__#.-$--#_',
      '__#-----#_',
      '__#######_',
      '__________',
    ],
    solution: 'RDDDLDDRRRUUUULRDDDDLLURDRRUULUULULLDRDDLDDRRRRUULUULULDDURRRDDDDLLULRRDRU',
  },
  {
    rows: [
      '__________',
      '___#####__',
      '_###---#__',
      '_#.-$--##_',
      '_#..$-$-#_',
      '_#-#-$--#_',
      '_#-#@-###_',
      '_#.---#___',
      '_######___',
      '__________',
    ],
    solution: 'DLLUUURURURRDLLLRRDLLRRURDLLDDRULUURRDLLRRRDLLULDDRDLL',
  },
  {
    rows: [
      '__________',
      '_########_',
      '_#.---#-#_',
      '_#-$--$-#_',
      '_#-#-##-#_',
      '_#--.*.-#_',
      '_##-$-#-#_',
      '__#-@---#_',
      '__#######_',
      '__________',
    ],
    solution: 'LUURUULRDDLLUUDDRDDRRRRUUUULLULDLLDDRRRLLLUURRDULLDDRRLDDRU',
  },
  {
    rows: [
      '##########',
      '#--------#',
      '#---$--$-#',
      '#-##-###-#',
      '#-#....#-#',
      '#-#-##-#-#',
      '#--$-@-$-#',
      '###-##--##',
      '__#----#__',
      '__######__',
    ],
    solution: 'RUULLLDDLLUUUURRURDRRURRDLLULLDDUURRDLULDLLLDDDDRRUURLDDLLUUUURRRDURRRRDDDDLDLUUDDDLLLUUU',
  },
  {
    rows: [
      '__________',
      '_#######__',
      '_#.---.#__',
      '_#-$$$-#__',
      '_#-$@$-##_',
      '_#.$$$--#_',
      '_#..-...#_',
      '_########_',
      '__________',
      '__________',
    ],
    solution: 'ULURRLDDRLUURDRDULLDDLRUULDLUDDURRDLRUURRDDUULLDDRDLUUURDLDDRRLLUURDURD',
  },
  {
    rows: [
      '##########',
      '#--#-----#',
      '#-$--$---#',
      '#-#*##.#-#',
      '#--.@.-$-#',
      '##-#**#-##',
      '#--$----.#',
      '#-##-##--#',
      '#----#---#',
      '##########',
    ],
    solution: 'LLLUURLDDRRRRRUUULLDRURDRRDDLDDLLLDDLLLUURUULUURRRURRRRDDDLLLLRRRRUULLDUULLDRURDRRDDLLRDDLLLDDLLLUURRRRRR',
  },
];

const WIN_ART = [
  '__________',
  '_-**--**-_',
  '_********_',
  '_********_',
  '_********_',
  '_-******-_',
  '_--****--_',
  '_---**---_',
  '_---@----_',
  '__________',
];

const CEL_FRAMES = 72;
const REP_DELAY = 14;
const REP_RATE = 6;
const STEP = { L: -1, R: 1, U: -10, D: 10 } as const;
type Dir = keyof typeof STEP;
const KEY: Record<Dir, 'left' | 'right' | 'up' | 'down'> = { L: 'left', R: 'right', U: 'up', D: 'down' };

/** Tile codes of a 10x10 sketch, with the keeper split out (tile under it = floor/goal). */
function decode(rows: string[]) {
  const tiles = rows.join('').split('').map((c) => LEGEND.indexOf(c));
  const keeper = tiles.findIndex((t) => t >= 6);
  const board = tiles.map((t) => (t >= 6 ? t - 4 : t));
  return { tiles, board, keeper };
}

/** Pure reference model of the rules, used to check the level data before trusting the ROM. */
function simulate(rows: string[], moves: string) {
  const { board, keeper } = decode(rows);
  let p = keeper;
  for (const m of moves) {
    const d = STEP[m as Dir];
    const t1 = board[p + d];
    if (t1 <= 1) continue;
    if (t1 >= CRATE) {
      const t2 = board[p + 2 * d];
      if (t2 <= 1 || t2 >= CRATE) continue;
      board[p + 2 * d] += 2;
      board[p + d] -= 2;
    }
    p += d;
  }
  return { board, keeper: p, solved: !board.includes(CRATE) };
}

function boot(memSize = 65536) {
  const asm = assemble(source, memSize);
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
  const boardBase = addr('board');
  const none = { left: false, right: false, up: false, down: false, action: false };
  const frame = (inputs: Partial<typeof none> = {}) => {
    cpu.setInputs({ ...none, ...inputs });
    const out = cpu.runSlice(100_000);
    expect(cpu.fault).toBeNull();
    expect(out.outcome).toBe('VBLANK');
  };
  const tap = (key: keyof typeof none) => {
    frame({ [key]: true });
    frame();
  };
  const board = () => Array.from(cpu.mem.slice(boardBase, boardBase + 100));
  const keeper = () => sym('pa') - boardBase;
  /** Jump to a level: poke the level index, then Action restarts (= loads) it. */
  const goto = (index: number) => {
    cpu.mem[addr('level')] = index;
    tap('action');
  };
  const pip = (i: number) => [cpu.mem[vram + 1 + 3 * i], cpu.mem[vram + 2 + 3 * i]];
  return { asm, cpu, vram, sym, frame, tap, board, keeper, goto, pip };
}

/** Expected 32x32 VRAM image for a level sketch (map area + HUD for level index `li`). */
function expectedScreen(rows: string[], li: number) {
  const { tiles } = decode(rows);
  const screen = new Array(1024).fill(0);
  for (let i = 0; i < 10; i++) {
    const c = i < li ? LIME : i === li ? YELLOW : SLATE;
    screen[1 + 3 * i] = c;
    screen[2 + 3 * i] = c;
  }
  tiles.forEach((t, i) => {
    const x0 = 1 + 3 * (i % 10);
    const y0 = 2 + 3 * Math.floor(i / 10);
    for (let k = 0; k < 9; k++) screen[(y0 + Math.floor(k / 3)) * 32 + x0 + (k % 3)] = SPRITES[t][k];
  });
  return screen;
}

describe('Crate Pusher ROM (sokoban.asm)', () => {
  it('assembles at 4K, 64K and 256K and fits the 4K program RAM', () => {
    for (const memSize of [4096, 65536, 262144]) {
      const asm = assemble(source, memSize);
      expect(asm.errors, `@ ${memSize}`).toEqual([]);
      expect(asm.words.length).toBeLessThan(3056);
    }
  });

  it('has a distinct 3x3 icon on its first line', () => {
    expect(source.split('\n')[0]).toMatch(/^; @icon: [0-9A-F]{3}-[0-9A-F]{3}-[0-9A-F]{3}\s*$/);
  });

  it('level data: 10 enclosed levels, crates = goals, and every listed solution solves its level', () => {
    expect(LEVELS).toHaveLength(10);
    for (const [i, lv] of LEVELS.entries()) {
      expect(lv.rows, `level ${i + 1}`).toHaveLength(10);
      const { tiles, board, keeper } = decode(lv.rows);
      expect(tiles.every((t) => t >= 0)).toBe(true);
      expect(tiles.filter((t) => t >= 6)).toHaveLength(1);
      const crates = board.filter((t) => t === CRATE || t === CRATE_ON_GOAL).length;
      const goals = board.filter((t) => t === GOAL || t === CRATE_ON_GOAL).length;
      expect(crates, `level ${i + 1}`).toBe(goals);
      expect(board.includes(CRATE)).toBe(true);
      // Everything the keeper can reach is walled in, away from the map edge
      const seen = new Set([keeper]);
      const stack = [keeper];
      while (stack.length) {
        const c = stack.pop()!;
        expect([c % 10, Math.floor(c / 10)].some((v) => v === 0 || v === 9), `level ${i + 1} leaks`).toBe(false);
        for (const d of Object.values(STEP)) {
          const n = c + d;
          expect(board[n], `level ${i + 1} leaks`).not.toBe(0);
          if (board[n] !== 1 && !seen.has(n)) {
            seen.add(n);
            stack.push(n);
          }
        }
      }
      expect(simulate(lv.rows, lv.solution).solved, `level ${i + 1}`).toBe(true);
      expect(simulate(lv.rows, lv.solution.slice(0, -1)).solved).toBe(false);
    }
  });

  it('draws level 1 exactly as designed, with the HUD pips', () => {
    const r = boot();
    r.frame();
    expect(r.sym('level')).toBe(0);
    expect(r.sym('mode')).toBe(0);
    const { board, keeper } = decode(LEVELS[0].rows);
    expect(r.board()).toEqual(board);
    expect(r.keeper()).toBe(keeper);
    expect(Array.from(r.cpu.mem.slice(r.vram, r.vram + 1024))).toEqual(expectedScreen(LEVELS[0].rows, 0));
  });

  it('loads every level (and the win art) exactly as sketched', () => {
    const r = boot();
    r.frame();
    for (const [i, rows] of [...LEVELS.map((l) => l.rows), WIN_ART].entries()) {
      r.goto(i);
      const { board, keeper } = decode(rows);
      expect(r.board(), `level ${i + 1}`).toEqual(board);
      expect(r.keeper()).toBe(keeper);
      if (i < 10) expect(Array.from(r.cpu.mem.slice(r.vram, r.vram + 1024))).toEqual(expectedScreen(rows, i));
    }
  });

  it('one press = one step; holding auto-repeats only after the delay; walls block', () => {
    const r = boot();
    r.frame();
    const start = r.keeper();
    r.tap('up');
    expect(r.keeper()).toBe(start - 10);
    r.tap('left'); // wall
    expect(r.keeper()).toBe(start - 10);
    // Hold Right: one step on the press, nothing more until the repeat delay runs out
    for (let f = 0; f < REP_DELAY; f++) r.frame({ right: true });
    expect(r.keeper()).toBe(start - 9);
    r.frame({ right: true });
    expect(r.keeper()).toBe(start - 8);
    for (let f = 0; f < REP_RATE - 1; f++) r.frame({ right: true });
    expect(r.keeper()).toBe(start - 8);
    r.frame({ right: true });
    expect(r.keeper()).toBe(start - 7); // against the east wall now
    for (let f = 0; f < 40; f++) r.frame({ right: true });
    expect(r.keeper()).toBe(start - 7);
    r.frame();
    expect(r.board()).toEqual(decode(LEVELS[0].rows).board);
  });

  it('pushes a crate; a crate cannot be pushed into a wall or into another crate', () => {
    const r = boot();
    r.frame();
    const lv1 = decode(LEVELS[0].rows);
    const crate = lv1.board.indexOf(CRATE);
    // Walk above the crate and push it down once, then into the wall below
    r.tap('up');
    r.tap('right');
    r.tap('down');
    expect(r.board()[crate]).toBe(FLOOR);
    expect(r.board()[crate + 10]).toBe(CRATE);
    expect(r.keeper()).toBe(crate);
    expect(lv1.board[crate + 20]).toBe(1);
    r.tap('down');
    expect(r.board()[crate + 10]).toBe(CRATE);
    expect(r.keeper()).toBe(crate);

    // Level 2: two crates in a row cannot be pushed together
    r.goto(1);
    const lv2 = decode(LEVELS[1].rows);
    expect(lv2.board[lv2.keeper - 10]).toBe(FLOOR);
    r.tap('up');
    r.tap('right'); // pushes the first crate next to the second one
    const b = r.board();
    expect(b[lv2.keeper - 10 + 2]).toBe(CRATE);
    expect(b[lv2.keeper - 10 + 3]).toBe(CRATE);
    r.tap('right');
    expect(r.board()).toEqual(b);
    expect(r.keeper()).toBe(lv2.keeper - 9);
    expect(r.sym('mode')).toBe(0);
  });

  it('Action restarts the current level', () => {
    const r = boot();
    r.frame();
    r.goto(2);
    for (const m of LEVELS[2].solution.slice(0, 10)) r.tap(KEY[m as Dir]);
    const { board, keeper } = decode(LEVELS[2].rows);
    expect(r.board()).not.toEqual(board); // a crate has moved
    r.tap('action');
    expect(r.board()).toEqual(board);
    expect(r.keeper()).toBe(keeper);
    expect(r.sym('level')).toBe(2);
  });

  it('replaying the solutions solves all 10 levels in order, then shows the win screen', () => {
    const r = boot();
    r.frame();
    for (const [i, lv] of LEVELS.entries()) {
      expect(r.sym('level')).toBe(i);
      expect(r.board(), `level ${i + 1} start`).toEqual(decode(lv.rows).board);
      for (const [n, m] of [...lv.solution].entries()) {
        expect(r.sym('mode'), `level ${i + 1} solved early at move ${n}`).toBe(0);
        r.tap(KEY[m as Dir]);
      }
      const want = simulate(lv.rows, lv.solution);
      expect(r.board(), `level ${i + 1} end`).toEqual(want.board);
      expect(r.keeper()).toBe(want.keeper);
      expect(r.sym('mode'), `level ${i + 1} not marked complete`).toBe(1);
      // Input is ignored during the celebration
      r.tap('action');
      r.tap('left');
      expect(r.board()).toEqual(want.board);
      for (let f = 0; f < CEL_FRAMES; f++) r.frame();
    }
    expect(r.sym('mode')).toBe(2);
    expect(r.sym('level')).toBe(10);
    expect(r.board()).toEqual(decode(WIN_ART).board);
    for (let i = 0; i < 10; i++) expect(r.pip(i)).toEqual([LIME, LIME]);
    // The crates of the win art sparkle
    const seen = new Set<number>();
    const heartPixel = r.vram + (2 + 3 * 2) * 32 + 1 + 3 * 4;
    for (let f = 0; f < 30; f++) {
      r.frame();
      seen.add(r.cpu.mem[heartPixel]);
    }
    expect(seen.size).toBe(2);
    // Walk around the heart, keeping the art intact.
    const winStart = r.keeper();
    r.tap('up');
    expect(r.keeper()).toBe(winStart); // heart blocks movement
    r.tap('down');
    expect(r.keeper()).toBe(winStart); // outer border blocks movement
    r.tap('left');
    r.tap('up');
    expect(r.keeper()).toBe(winStart - 11);
    expect(r.sym('mode')).toBe(2);
    expect(r.board()).toEqual(decode(WIN_ART).board);
    // Action plays again from level 1.
    r.tap('action');
    expect(r.sym('mode')).toBe(0);
    expect(r.sym('level')).toBe(0);
    expect(r.board()).toEqual(decode(LEVELS[0].rows).board);
    expect(Array.from(r.cpu.mem.slice(r.vram, r.vram + 1024))).toEqual(expectedScreen(LEVELS[0].rows, 0));
    expect(r.pip(0)).toEqual([YELLOW, YELLOW]);
    expect(r.pip(1)).toEqual([SLATE, SLATE]);
  });

  it('plays all ten levels after entering the Breakout cheat combo', () => {
    const r = boot(4096);
    r.frame();
    for (const move of 'LRLRU') r.tap(KEY[move as Dir]);
    r.tap('action');
    expect(r.sym('bot')).toBe(0);

    for (const move of 'LRLRUU') r.tap(KEY[move as Dir]);
    expect(r.sym('bot')).toBe(0);
    r.frame({ action: true });
    expect(r.sym('bot')).toBe(1);
    expect(r.board()).toEqual(decode(LEVELS[0].rows).board);

    for (const [i, { rows, solution }] of LEVELS.entries()) {
      expect(r.sym('level')).toBe(i);
      const frameLimit = 4 * solution.length + 1;
      for (let f = 0; f < frameLimit && r.sym('mode') === 0; f++) r.frame();
      expect(r.sym('mode'), `level ${i + 1} wasn't solved`).toBe(1);
      expect(r.board()).toEqual(simulate(rows, solution).board);
      for (let f = 0; f < CEL_FRAMES; f++) r.frame();
    }
    expect(r.sym('mode')).toBe(2);
    expect(r.sym('bot')).toBe(0);
    r.tap('action');
    expect(r.sym('level')).toBe(0);
    expect(r.board()).toEqual(decode(LEVELS[0].rows).board);
  });

  it('hands over an in-progress solution without restarting, even on Space', () => {
    const r = boot(4096);
    r.frame();
    for (const move of 'LRLRUU') r.tap(KEY[move as Dir]);
    r.tap('action');
    const board = r.board();
    const keeper = r.keeper();
    expect(board).not.toEqual(decode(LEVELS[0].rows).board);

    r.cpu.mem[r.asm.symbols.get('AUTOPLAY_STATE')!] = 2;
    r.tap('action');
    expect(r.sym('bot')).toBe(0);
    expect(r.sym('mode')).toBe(0);
    expect(r.board()).toEqual(board);
    expect(r.keeper()).toBe(keeper);
    r.tap('up');
    expect(r.keeper()).toBe(keeper - 10);
    r.tap('action');
    expect(r.board()).toEqual(decode(LEVELS[0].rows).board);
  });

  it('plays sounds: footstep tick, push thud, goal chime', () => {
    const r = boot();
    r.frame();
    const reg = (ch: number, k: 'NOTE' | 'VOL' | 'LEN') => r.sym(`SND${ch}_${k}`);
    r.frame({ up: true });
    expect([reg(0, 'NOTE'), reg(0, 'VOL')]).toEqual([61, 3]);
    r.frame();
    r.goto(0);
    r.frame({ right: true }); // push the crate (not onto the goal yet)
    expect([reg(1, 'NOTE'), reg(1, 'VOL')]).toEqual([25, 8]);
    expect(reg(2, 'VOL')).toBe(0);
    r.frame();
    r.frame({ right: true }); // onto the goal: chime, then the jingle
    expect([reg(2, 'NOTE'), reg(2, 'VOL')]).toEqual([68, 6]);
    const jingle: number[] = [];
    for (let f = 0; f < 200; f++) {
      r.frame();
      if (reg(0, 'NOTE') !== jingle[jingle.length - 1]) jingle.push(reg(0, 'NOTE'));
      for (let ch = 0; ch < 3; ch++) {
        expect(reg(ch, 'NOTE')).toBeGreaterThanOrEqual(0);
        expect(reg(ch, 'NOTE')).toBeLessThanOrEqual(88);
        expect(reg(ch, 'VOL')).toBeLessThanOrEqual(15);
      }
    }
    expect(jingle.slice(0, 4)).toEqual([52, 56, 59, 64]);
  });

  it('never faults or halts under long random input at 4K and 64K, and keeps crates intact', () => {
    let seed = 4242;
    const rand = () => {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff;
    };
    for (const memSize of [4096, 65536]) {
      const r = boot(memSize);
      let held = { left: false, right: false, up: false, down: false, action: false };
      for (let f = 0; f < 3000; f++) {
        if (f % 3 === 0) {
          held = {
            left: rand() < 0.3,
            right: rand() < 0.3,
            up: rand() < 0.3,
            down: rand() < 0.3,
            action: rand() < 0.03,
          };
        }
        r.frame(held);
        expect(r.cpu.status).toBe('RUNNING');
        if (r.sym('mode') !== 2) {
          const lv = decode(LEVELS[r.sym('level')].rows).board;
          const count = (b: number[], codes: number[]) => b.filter((t) => codes.includes(t)).length;
          const b = r.board();
          expect(count(b, [CRATE, CRATE_ON_GOAL])).toBe(count(lv, [CRATE, CRATE_ON_GOAL]));
          expect(count(b, [1])).toBe(count(lv, [1]));
          expect([FLOOR, GOAL]).toContain(b[r.keeper()]);
        }
      }
    }
  }, 60_000);

  it('survives the shared built-in ROM mashing test (left/right/action only)', () => {
    // Same procedure as the 'no built-in ROM faults under random input mashing' test in presets.test.ts
    let seed = 12345;
    const rand = () => {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed / 0x7fffffff;
    };
    for (const memSize of [4096, 65536]) {
      const asm = assemble(source, memSize);
      const cpu = new SubleqCPU({ memSize });
      cpu.loadProgram(asm.words, true);
      let held = { left: false, right: false, action: false };
      for (let f = 0; f < 3000; f++) {
        if (f % 4 === 0) held = { left: rand() < 0.4, right: rand() < 0.4, action: rand() < 0.15 };
        cpu.setInputs(held);
        const out = cpu.runSlice(200_000);
        expect(cpu.fault, `@ ${memSize}, frame ${f}`).toBeNull();
        expect(out.outcome).toBe('VBLANK');
      }
    }
  }, 60_000);

  it('per-frame work stays well under the 100k-instruction budget', () => {
    const r = boot();
    let worst = 0;
    let last = r.cpu.cycles;
    const step = (inputs: Parameters<typeof r.frame>[0] = {}) => {
      r.frame(inputs);
      worst = Math.max(worst, r.cpu.cycles - last);
      last = r.cpu.cycles;
    };
    step();
    for (const lv of LEVELS.slice(0, 3)) {
      for (const m of lv.solution) {
        step({ [KEY[m as Dir]]: true });
        step();
      }
      for (let f = 0; f < CEL_FRAMES + 2; f++) step();
    }
    step({ action: true });
    expect(worst).toBeLessThan(60_000);
  });
});
