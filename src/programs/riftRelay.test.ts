import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { InputState, SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS } from './presets';

function boot() {
  const rom = BUILTIN_PROGRAMS.find((program) => program.id === 'preset:signal-steps')!;
  const memSize = rom.minMemSize!;
  const asm = assemble(rom.source, memSize);
  expect(asm.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize });
  cpu.loadProgram(asm.words, true);
  const vram = cpu.layout.vramBase;
  const address = (name: string) => asm.symbols.get(name)!;
  const get = (name: string) => cpu.mem[address(name)];
  const pixel = (x: number, y: number) => cpu.mem[vram + y * 32 + x];
  const frame = (input: Partial<InputState> = {}) => {
    cpu.setInputs({ left: false, right: false, up: false, down: false, action: false, ...input });
    const result = cpu.runSlice(100_000);
    expect(result.outcome, cpu.fault?.message).toBe('VBLANK');
  };
  const move = (command: string) => {
    while (get('tick') > 1) frame();
    frame({
      right: command === 'R' || command === 'J',
      left: command === 'L' || command === 'K',
      action: command === 'J' || command === 'K' || command === 'U',
    });
  };
  frame();
  return { cpu, address, get, pixel, frame, move };
}

describe('Rift Relay ROM', () => {
  it('collects a cell and restarts the room after a fall', () => {
    const { cpu, address, get, pixel, move } = boot();
    expect(pixel(3, 25)).toBe(12);
    expect(get('cam_y')).toBe(32);
    for (let i = 0; i < 9; i++) move('R');
    expect(get('cells')).toBe(1);
    expect(pixel(0, 0)).toBe(11);
    for (let i = 0; i < 8; i++) move('R');
    expect(get('cam_x')).toBe(5);
    for (let i = 0; i < 5; i++) move('.');
    expect(get('px')).toBe(3);
    expect(get('cells')).toBe(0);
    expect(cpu.mem[address('world') + 57 * 96 + 12]).toBe(10);
    expect(get('SND2_VOL')).toBeGreaterThan(0);
  });

  it('scrolls in all four directions and completes all six stations', () => {
    const { get, pixel, frame, move } = boot();
    // J and K jump right and left. U jumps in place. A dot waits one tick.
    const routes = [
      'RRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRRRRRRRJRRRRRRRRRRRR.RRRRRRRRRRRRRR',
      'RRRRRRRRRRRRJRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRR',
      'RRRRRRRRRRRJRRRRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRJRRRRRRRRRRRRRRJRRRRRRRRRRRRRJRRRRRRRRRKL.R.L..LLLLLLLLLLLLKLLLLLLLLLLLLLLLKLLLLLLLLLLLLLLLLLLLLKLLLLLLLLLLLL..KLLLLLLLLLLLLLLLLLLLLL',
      'RRRRRRRRRRRRRRRRRRRRRRJRRRRRL.RRRRRRRRRRRRRRRRRRRRRRRRRRRL.LRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRRRRLLLLLKLLLLRRRRR.JRLLLL.LL...JRLRR.RRRRRRRJRR.RRRRRRR',
      'RRRRRRRJRRRRRRRRRRRRRRRRRRJRRRRRRRRRRR.JRRRRRRRRRRRRRJRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRRLLKLLLLLLLLLLLLLLLLLLLLKLLLLLLLLLLLLLKLLLLLLLLLLLLLLLLLLLLKLLLLLLLLLLLLLLLKLLLLLLRLLLLL...',
      'RRRRRRRRRRRJRRRRRRRRRRRRRRRRJRRRRRRRRRRRR..JRRRRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRJRRRRRRRRRRRLLLLLLKLLLLLLLLLLLLLLLKLLLLLLLLLLLLL.KLLLLLLLLLLLLL.KLLLLLLLLLLLLLLLKLLLLLLLLLLLLLLKLLLLL.R.LLLLLRRRRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRRRRJRRRRRRRRRRR..L.JRRRRR........JRRRRRRRRRRRRR',
    ];
    const scrolling = new Set<string>();
    for (const [room, route] of routes.entries()) {
      expect(get('room')).toBe(room);
      const startEnemy = get('enemy_state');
      for (const [step, command] of [...route].entries()) {
        const x = get('cam_x');
        const y = get('cam_y');
        const playerX = get('px');
        const playerY = get('py');
        move(command);
        if (get('room') !== room) break;
        expect(Math.abs(get('px') - playerX), `station ${room + 1}, tick ${step + 1}, from (${playerX}, ${playerY})`).toBeLessThanOrEqual(1);
        if (room === 1 && step === 0) expect(get('enemy_state')).toBe(startEnemy + 1);
        if (get('cam_x') > x) scrolling.add('right');
        if (get('cam_x') < x) scrolling.add('left');
        if (get('cam_y') > y) scrolling.add('down');
        if (get('cam_y') < y) scrolling.add('up');
      }
      expect(get('room'), `station ${room + 1}, ended at (${get('px')}, ${get('py')}) with ${get('cells')} cells`).toBe(room + 1);
    }
    expect(scrolling).toEqual(new Set(['left', 'right', 'up', 'down']));
    expect([pixel(29, 0), pixel(30, 0), pixel(31, 0)]).toEqual([11, 11, 11]);
    expect(pixel(1, 6)).toBe(11); // WIN banner
    expect(pixel(15, 18)).toBe(15); // robot lens
    expect(pixel(15, 20)).toBe(12); // robot body
    expect(pixel(6, 26)).toBe(6); // SPACE prompt
    frame({ left: true });
    expect(get('room')).toBe(6);
    expect(pixel(15, 20)).toBe(12);
    frame({ action: true });
    expect(get('room')).toBe(0);
    expect(pixel(3, 25)).toBe(12);
  });
});
