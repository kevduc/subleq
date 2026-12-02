import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { InputState, SubleqCPU } from '../core/cpu';
import lanternLode from './lanternLode.asm?raw';

const directions = { left: -1, right: 1, up: -16, down: 16 };
type Direction = keyof typeof directions;

function boot() {
  const asm = assemble(lanternLode, 4096);
  expect(asm.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize: 4096 });
  cpu.loadProgram(asm.words, true);
  const read = (name: string) => cpu.mem[asm.symbols.get(name)!];
  const board = asm.symbols.get('board')!;
  const tile = (x: number, y: number) => cpu.mem[board + y * 16 + x];
  const pixel = (x: number, y: number) => cpu.mem[cpu.layout.vramBase + y * 32 + x];
  const frame = (input: Partial<InputState> = {}) => {
    cpu.setInputs({ left: false, right: false, up: false, down: false, action: false, ...input });
    const result = cpu.runSlice(40_000);
    expect(result.outcome, cpu.fault?.message).toBe('VBLANK');
  };
  const move = (dir: Direction) => {
    for (let i = 0; read('player_wait') > 1 && i < 5; i++) frame();
    frame({ [dir]: true });
  };
  frame();
  return { cpu, read, board, tile, pixel, frame, move };
}

describe('Lantern Lode ROM', () => {
  it('digs soil, redraws open tunnels, and blocks slate', () => {
    const { read, board, tile, pixel, move } = boot();
    expect(read('player')).toBe(board + 2 * 16 + 2);
    expect([pixel(4, 7), pixel(5, 7), pixel(4, 8), pixel(5, 8)]).toEqual([10, 7, 12, 12]);
    expect([1, 2]).toContain(tile(3, 2));
    move('right');
    expect(tile(3, 2)).toBe(0);
    expect(read('SND2_VOL')).toBeGreaterThan(0);
    move('down');
    expect(tile(3, 3)).toBe(6);
    expect(read('player')).toBe(board + 2 * 16 + 3);
    move('right');
    expect(pixel(6, 7)).toBe(1);
  });

  it('loses on contact, retries with Space, and can repel a creature with the lantern', () => {
    const { read, board, frame, move } = boot();
    const approachCrawler = () => {
      move('down');
      move('down');
      move('down');
      move('right');
    };
    approachCrawler();
    for (let i = 0; i < 6; i++) frame();
    expect(read('mode')).toBe(1);
    expect(read('SND1_NOTE')).toBe(22);
    frame({ action: true });
    expect(read('mode')).toBe(0);
    expect(read('player')).toBe(board + 2 * 16 + 2);
    approachCrawler();
    frame({ action: true });
    for (let i = 0; i < 6; i++) frame();
    expect(read('mode')).toBe(0);
    expect(read('crawler')).toBe(board + 5 * 16 + 13);
    expect(read('SND1_NOTE')).toBe(47);
    expect(read('cooldown')).toBeGreaterThan(read('flash'));
  });

  it('collects every geode and takes the lift through all three caverns', () => {
    const { read, cpu, board, tile, pixel, move, frame } = boot();
    const walkTo = (goal: number) => {
      const start = read('player') - board;
      const queue: { cell: number; route: Direction[] }[] = [{ cell: start, route: [] }];
      const visited = new Set([start]);
      for (const { cell, route } of queue) {
        if (cell === goal) {
          route.forEach(move);
          return;
        }
        for (const direction of Object.keys(directions) as Direction[]) {
          const next = cell + directions[direction];
          const x = next % 16;
          const y = Math.floor(next / 16);
          const patrolLane = (y === 5 && x >= 2 && x <= 13) || (x === 11 && y >= 3 && y <= 11);
          if (visited.has(next) || patrolLane || tile(x, y) === 6) continue;
          visited.add(next);
          queue.push({ cell: next, route: [...route, direction] });
        }
      }
      throw new Error(`Cannot reach tile ${goal} in cavern ${read('level') + 1}`);
    };

    for (let level = 0; level < 3; level++) {
      expect(read('level')).toBe(level);
      const geodes = [...cpu.mem.subarray(board, board + 224)]
        .flatMap((value, index) => value === 3 ? [index] : []);
      expect(geodes).toHaveLength(5);
      geodes.forEach(walkTo);
      expect(read('gems_left')).toBe(0);
      expect(pixel(5, 0)).toBe(14);
      expect(tile(2, 2)).toBe(5);
      walkTo(2 * 16 + 2);
    }
    expect(read('mode')).toBe(2);
    expect(read('SND1_NOTE')).toBe(76);
    frame({ action: true });
    expect(read('level')).toBe(0);
    expect(read('gems_left')).toBe(5);
  });
});
