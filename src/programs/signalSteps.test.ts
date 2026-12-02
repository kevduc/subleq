import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { InputState, SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS } from './presets';

function boot() {
  const rom = BUILTIN_PROGRAMS.find((program) => program.id === 'preset:signal-steps')!;
  const asm = assemble(rom.source, 4096);
  expect(asm.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize: 4096 });
  cpu.loadProgram(asm.words, true);
  const vram = cpu.layout.vramBase;
  const get = (name: string) => cpu.mem[asm.symbols.get(name)!];
  const pixel = (x: number, y: number) => cpu.mem[vram + y * 32 + x];
  const frame = (input: Partial<InputState> = {}) => {
    cpu.setInputs({ left: false, right: false, up: false, down: false, action: false, ...input });
    expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
  };
  const move = (command: string) => {
    while (get('tick') > 1) frame();
    frame({ right: command === 'R' || command === 'J', left: command === 'L', action: command === 'J' });
  };
  frame();
  return { get, pixel, frame, move };
}

describe('Signal Steps ROM', () => {
  it('collects a cell and restarts the room after a fall', () => {
    const { get, pixel, move } = boot();
    expect(pixel(2, 26)).toBe(12);
    expect(pixel(31, 26)).toBe(6);
    move('R');
    move('R');
    expect(get('cells')).toBe(1);
    expect(pixel(0, 0)).toBe(11);
    for (let i = 0; i < 9; i++) move('R');
    expect(get('px')).toBe(2);
    expect(get('cells')).toBe(0);
    expect(pixel(4, 26)).toBe(10);
    expect(get('SND2_VOL')).toBeGreaterThan(0);
  });

  it('can jump through all three rooms, win, and restart with Space', () => {
    const { get, pixel, frame, move } = boot();
    // J moves right while jumping. A dot waits for one physics tick.
    const routes = [
      "RRJRRRRRRRRRRRRRLJRRRRRRRRRRR.LRRR",
      "RRRRJRRRRRRRRRRJRRRRRRRRRRRR",
      "RRRRJRRRRRRRRRRRRRRRRRJRLRRRRRRRR"
    ];
    for (const [room, route] of routes.entries()) {
      expect(get('room')).toBe(room);
      if (room === 2) {
        // Check the spike on the first ledge before using the safe route.
        for (let i = 0; i < 6; i++) move('R');
        expect(get('px')).toBe(2);
        expect(get('cells')).toBe(0);
        expect(pixel(8, 27)).toBe(8);
      }
      for (const command of route) move(command);
      expect(get('room')).toBe(room + 1);
    }
    expect([pixel(29, 0), pixel(30, 0), pixel(31, 0)]).toEqual([11, 11, 11]);
    expect(pixel(1, 6)).toBe(11); // WIN banner
    expect(pixel(15, 18)).toBe(15); // robot lens
    expect(pixel(15, 20)).toBe(12); // robot body
    expect(pixel(6, 26)).toBe(6); // SPACE prompt
    frame({ left: true });
    expect(get('room')).toBe(3);
    expect(pixel(15, 20)).toBe(12);
    frame({ action: true });
    expect(get('room')).toBe(0);
    expect(pixel(2, 26)).toBe(12);
  });
});
