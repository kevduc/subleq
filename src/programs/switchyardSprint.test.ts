import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { InputState, SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS, smallestMemSizeFor } from './presets';
import source from './switchyardSprint.asm?raw';

const routes = [
  'RJ R R R R R R R R R RJ',
  'R WJ W W R R R R W WJ R R R R R R W W W WJ',
  'W WJ L W R R R WJ W R R R R WJ W R R R R RJ',
  'W WJ W W W R R WJ R R R R W WJ R R R R R R',
];

function boot() {
  const preset = BUILTIN_PROGRAMS.find(({ id }) => id === 'preset:switchyard-sprint')!;
  const memSize = smallestMemSizeFor(preset);
  const asm = assemble(source, memSize);
  expect(asm.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize });
  cpu.loadProgram(asm.words, true);
  const value = (name: string) => cpu.mem[asm.symbols.get(name)!];
  const pixel = (x: number, y: number) => cpu.mem[cpu.layout.vramBase + y * 32 + x];
  const frame = (input: Partial<InputState> = {}) => {
    cpu.setInputs({ left: false, right: false, up: false, down: false, action: false, ...input });
    expect(cpu.runSlice(45_000).outcome, cpu.fault?.message).toBe('VBLANK');
  };
  const tick = (action: string) => {
    for (let i = 0; i < 5; i++) {
      frame({ left: action[0] === 'L', right: action[0] === 'R', action: action.endsWith('J') });
    }
  };
  const play = (route: string) => route.split(' ').forEach(tick);
  frame();
  return { value, pixel, frame, tick, play };
}

describe('Switchyard Sprint ROM', () => {
  it('buffers a short jump press, stops at walls, and retries a crash in the current room', () => {
    const { value, pixel, frame, tick } = boot();
    expect(value('player')).toBe(194);
    expect(pixel(4, 27)).toBe(15);
    tick('L');
    tick('L');
    expect(value('player')).toBe(193);
    frame({ up: true });
    for (let i = 0; i < 4; i++) frame();
    expect(value('player')).toBe(177);
    expect(value('SND0_NOTE')).toBe(57);

    for (let i = 0; i < 7; i++) tick('W');
    for (let i = 0; i < 9 && value('mode') === 0; i++) tick('R');
    expect(value('mode')).toBe(1);
    expect(pixel(30, 0)).toBe(8);
    frame({ action: true });
    expect(value('mode')).toBe(0);
    expect(value('player')).toBe(194);
    expect(value('key_held')).toBe(0);
  });

  it('renders the gate opening from a plate and closes it once the timer expires', () => {
    const { play, tick, value, pixel } = boot();
    play(routes[0]);
    expect(value('room_number')).toBe(2);
    expect(pixel(16, 27)).toBe(14);
    tick('R');
    expect(value('gate_time')).toBe(18);
    expect(pixel(16, 27)).toBe(2);
    expect(pixel(19, 0)).toBe(14);
    for (let i = 0; i < 18; i++) tick('W');
    expect(value('gate_time')).toBe(0);
    expect(pixel(16, 27)).toBe(14);
    expect(pixel(19, 0)).toBe(5);
  });

  it('has a playable route through all four rooms and animates the win screen', () => {
    const { play, frame, value, pixel } = boot();
    for (const [i, route] of routes.entries()) {
      expect(value('room_number')).toBe(i + 1);
      expect(value('mode')).toBe(0);
      play(route);
    }
    expect(value('mode')).toBe(2);
    expect(value('SND2_NOTE')).toBe(84);
    expect(pixel(4, 11)).toBe(12);
    expect(pixel(6, 7)).toBe(0);
    for (let i = 0; i < 16; i++) frame();
    expect(pixel(6, 7)).toBe(14);
    frame({ action: true });
    expect(value('room_number')).toBe(1);
    expect(value('mode')).toBe(0);
  });
});
