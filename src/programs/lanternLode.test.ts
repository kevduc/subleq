import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { InputState, SubleqCPU } from '../core/cpu';
import lanternLode from './lanternLode.asm?raw';

const directions = { left: -1, right: 1, up: -16, down: 16 };
type Direction = keyof typeof directions;

function boot() {
  const memSize = 8192;
  const asm = assemble(lanternLode, memSize);
  expect(asm.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize });
  cpu.loadProgram(asm.words, true);
  const read = (name: string) => cpu.mem[asm.symbols.get(name)!];
  const board = asm.symbols.get('board')!;
  const tile = (x: number, y: number) => cpu.mem[board + y * 16 + x];
  const drops = asm.symbols.get('drops')!;
  const pile = (x: number, y: number) => cpu.mem[drops + y * 16 + x];
  const pixel = (x: number, y: number) => cpu.mem[cpu.layout.vramBase + y * 32 + x];
  const frame = (input: Partial<InputState> = {}) => {
    cpu.setInputs({ left: false, right: false, up: false, down: false, action: false, ...input });
    expect(cpu.runSlice(45_000).outcome, cpu.fault?.message).toBe('VBLANK');
  };
  const stroke = (dir: Direction) => {
    for (let i = 0; read('player_wait') > 1 && i < 5; i++) frame();
    frame({ [dir]: true });
  };
  const move = (dir: Direction) => {
    const start = read('player');
    for (let i = 0; i < 3 && read('player') === start; i++) stroke(dir);
    expect(read('player'), `moving ${dir} from world cell ${start - board}`).toBe(start + directions[dir]);
  };
  const walkTo = (x: number, y: number) => {
    const goal = y * 16 + x;
    const start = read('player') - board;
    const queue: { cell: number; path: Direction[] }[] = [{ cell: start, path: [] }];
    const visited = new Set([start]);
    for (const { cell, path } of queue) {
      if (cell === goal) {
        path.forEach(move);
        return;
      }
      for (const dir of Object.keys(directions) as Direction[]) {
        const next = cell + directions[dir];
        if (next < 0 || next >= 56 * 16 || visited.has(next)) continue;
        const nx = next % 16;
        const ny = Math.floor(next / 16);
        const terrain = tile(nx, ny);
        const patrolLane = ((ny === 10 || ny === 40) && nx >= 2 && nx <= 13)
          || (nx === 12 && ny >= 21 && ny <= 30);
        if (patrolLane || terrain === 6 || terrain === 7 || (terrain <= 3 && terrain > read('tier'))) continue;
        visited.add(next);
        queue.push({ cell: next, path: [...path, dir] });
      }
    }
    throw new Error(`Could not reach world cell ${goal}`);
  };
  frame();
  return { read, board, tile, pile, pixel, frame, stroke, move, walkTo };
}

describe('Lantern Lode ROM', () => {
  it('starts above ground and flips the crawler sprite when it turns', () => {
    const { read, board, tile, pixel, frame, move } = boot();
    expect(read('player')).toBe(board + 2 * 16 + 3);
    expect([pixel(6, 7), pixel(7, 7), pixel(6, 8), pixel(7, 8)]).toEqual([10, 7, 2, 2]);
    expect(pixel(14, 5)).toBe(12);
    expect(pixel(14, 11)).toBe(11);
    expect(pixel(10, 15)).toBe(15);
    expect(pixel(3, 0)).toBe(13);
    expect([pixel(8, 23), pixel(9, 23)]).toEqual([7, 2]);
    for (let i = 0; i < 38; i++) frame();
    expect(read('crawler')).toBe(board + 10 * 16 + 2);
    expect([pixel(4, 23), pixel(5, 23)]).toEqual([2, 7]);
    move('down');
    move('down');
    expect(tile(3, 4)).toBe(0);
    expect(read('SND1_VOL')).toBeGreaterThan(0);
  });

  it('stuns a nearby crawler with a visible flash and loses on contact without one', () => {
    const caught = boot();
    caught.walkTo(3, 9);
    caught.stroke('down');
    expect(caught.read('mode')).toBe(1);
    const lit = boot();
    lit.walkTo(3, 9);
    lit.frame({ action: true });
    expect(lit.read('mode')).toBe(0);
    expect(lit.read('crawler')).toBe(lit.board + 10 * 16 + 3);
    expect(lit.read('crawler_hurt')).toBeGreaterThan(0);
    const crawlerRow = 3 + 2 * (10 - lit.read('camera_y'));
    expect([lit.pixel(6, crawlerRow), lit.pixel(7, crawlerRow)]).toEqual([7, 9]);
  });

  it('loops the cave theme and counts geodes toward drill upgrades only when carried', () => {
    const { read, pixel, frame, stroke, walkTo } = boot();
    const notes = [];
    for (let i = 0; i < 33 * 14; i++) {
      frame();
      if (i % 14 === 0) notes.push(read('SND2_NOTE'));
    }
    expect(notes.slice(0, 4)).toEqual([40, 0, 47, 0]);
    expect(notes.at(-1)).toBe(notes[0]);

    walkTo(5, 6);
    walkTo(11, 8);
    walkTo(3, 9);
    stroke('down');
    for (let i = 0; i < 460 && read('mode') === 0; i++) frame();
    expect(read('mode')).toBe(1);
    frame({ action: true });
    walkTo(7, 14);
    expect(read('geodes')).toBe(1);
    expect(read('tier')).toBe(1);
    expect(pixel(3, 0)).toBe(13);

    walkTo(3, 9);
    while (read('player_wait') > 1) frame();
    frame({ down: true, action: true });
    expect(read('geodes')).toBe(3);
    expect(read('tier')).toBe(2);
    expect(pixel(3, 0)).toBe(11);
  });

  it('drops carried geodes on defeat and lets the miner recover them on the way to the boss', () => {
    const { read, board, tile, pile, pixel, frame, stroke, move, walkTo } = boot();
    walkTo(1, 17);
    stroke('down');
    expect(read('player_y')).toBe(17);
    expect(tile(1, 18)).toBe(2);
    expect(read('camera_y')).toBe(11);

    walkTo(5, 6);
    walkTo(11, 8);
    walkTo(7, 14);
    expect(read('tier')).toBe(2);
    expect(pixel(2, 0)).toBe(15);
    expect(pixel(3, 0)).toBe(11);
    expect(pixel(15, 0)).toBe(5);
    walkTo(1, 17);
    stroke('down');
    expect(read('player_y')).toBe(17);
    stroke('down');
    expect(read('player_y')).toBe(18);

    walkTo(6, 21);
    walkTo(3, 27);
    walkTo(9, 30);
    expect(read('tier')).toBe(3);
    walkTo(1, 32);
    stroke('down');
    stroke('down');
    expect(tile(1, 33)).toBe(3);
    stroke('down');
    expect(tile(1, 33)).toBe(0);

    walkTo(4, 35);
    expect(read('recharge')).toBe(80);
    walkTo(5, 37);
    stroke('down');
    expect(read('mode')).toBe(1);
    expect(tile(5, 38)).toBe(7);
    expect(pile(5, 37)).toBe(7);
    expect(pile(5, 38)).toBe(0);
    frame({ action: true });
    expect(read('mode')).toBe(0);
    expect(read('player')).toBe(board + 2 * 16 + 3);
    expect(read('camera_y')).toBe(0);
    expect(read('tier')).toBe(3);
    expect(read('geodes')).toBe(0);
    expect(read('recharge')).toBe(108);
    expect(tile(1, 33)).toBe(0);
    expect(tile(4, 35)).toBe(0);

    walkTo(5, 36);
    const pileRow = 3 + 2 * (37 - read('camera_y'));
    expect([pixel(10, pileRow), pixel(11, pileRow)]).toEqual([14, 10]);
    move('down');
    expect(read('geodes')).toBe(7);
    expect(read('recharge')).toBe(80);
    expect(pile(5, 37)).toBe(0);

    walkTo(9, 41);
    walkTo(12, 45);
    expect(read('recharge')).toBe(66);
    walkTo(8, 48);
    expect(read('arena_entered')).toBe(1);
    expect(read('camera_y')).toBe(42);
    expect(pixel(22, 0)).toBe(8);
    move('down');
    move('down');

    let sawWarning = false;
    let sawFallingEmber = false;
    let sawBossFlash = false;
    for (let i = 0; i < 300 && read('mode') === 0; i++) {
      const hazard = read('hazard');
      const playerX = read('player_x');
      if (hazard > 0) {
        sawWarning ||= read('warning') > 0;
        sawFallingEmber ||= read('warning') === 0 && read('hazard_y') > 48;
      }
      const targeted = hazard > 0 && (hazard - board) % 16 === playerX;
      frame({
        action: read('cooldown') === 0 && read('action_prev') === 0,
        left: targeted && playerX === 8,
        right: targeted && playerX !== 8,
      });
      if (read('boss_hp') === 2 && read('boss_hurt') > 0) {
        const bossX = (read('boss') - board) % 16;
        const bossRow = 3 + 2 * (52 - read('camera_y'));
        sawBossFlash ||= pixel(2 * bossX + 1, bossRow) === 7;
      }
    }
    expect(sawWarning).toBe(true);
    expect(sawFallingEmber).toBe(true);
    expect(sawBossFlash).toBe(true);
    expect(read('boss_hp')).toBe(0);
    expect(read('mode')).toBe(2);
    expect(read('SND0_NOTE')).toBe(72);
    expect(pixel(2, 9)).toBe(10);
    frame();
    expect(read('SND2_NOTE')).toBe(52);
    for (let i = 0; i < 15; i++) frame();
    expect(pixel(2, 9)).toBe(11);
    frame({ action: true });
    expect(read('player_y')).toBe(2);
    expect(read('geodes')).toBe(0);
    expect(tile(4, 35)).toBe(4);
    expect(pixel(22, 0)).toBe(0);
  });
});
