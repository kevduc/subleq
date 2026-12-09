import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { InputState, SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS, smallestMemSizeFor } from './presets';
import source from './switchyardSprint.asm?raw';

const routes = [
  'RJ R R R R R R R R R RJ',
  'R WJ W W R R R R W WJ R R R R R R W W W WJ',
  'W WJ L W R R R WJ W R R R R WJ W R R R R RJ',
  'W WJ W W W R R WJ W R R R R WJ R R R R R R',
];
const cheatCombo: Array<keyof InputState> = ['left', 'right', 'left', 'right', 'up', 'up', 'action'];

function boot() {
  const preset = BUILTIN_PROGRAMS.find(({ id }) => id === 'preset:switchyard-sprint')!;
  const memSize = smallestMemSizeFor(preset);
  const asm = assemble(source, memSize);
  expect(asm.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize });
  cpu.loadProgram(asm.words, true);
  const address = (name: string) => asm.symbols.get(name)!;
  const value = (name: string) => cpu.mem[address(name)];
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
  const enterCheat = (combo = cheatCombo) => {
    for (const key of combo) {
      frame({ [key]: true });
      frame();
    }
  };
  frame();
  return { cpu, address, value, pixel, frame, tick, play, enterCheat };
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
    expect(value('SND1_NOTE')).toBe(32);
    expect(pixel(16, 27)).toBe(14);
    expect(pixel(19, 0)).toBe(5);
  });

  it('draws a player-height purple doorway that turns green when the key is collected', () => {
    const { pixel, play, value } = boot();
    expect([pixel(26, 25), pixel(27, 25), pixel(26, 27), pixel(27, 28)]).toEqual([0, 0, 13, 14]);
    play('RJ R R R R');
    expect(value('key_held')).toBe(1);
    expect([pixel(26, 25), pixel(27, 25), pixel(26, 27), pixel(27, 28)]).toEqual([0, 0, 11, 0]);
  });

  it.each([
    { room: 3, start: 195, end: 202 },
    { room: 4, start: 135, end: 139 },
  ])('patrols the full lane and turns around in room $room', ({ room, start, end }) => {
    const { play, tick, value } = boot();
    routes.slice(0, room - 1).forEach(play);
    expect(value('room_number')).toBe(room);
    expect(value('drone')).toBe(start);
    for (let i = 0; i < 3 * (end - start); i++) tick('W');
    expect(value('drone')).toBe(end);
    expect(value('drone_step')).toBe(1);
    for (let i = 0; i < 3 * (end - start); i++) tick('W');
    expect(value('drone')).toBe(start);
    expect(value('drone_step')).toBe(-1);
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
    expect(pixel(2, 11)).toBe(12);
    expect(pixel(29, 11)).toBe(12);
    expect(pixel(2, 0)).toBe(0);
    expect(pixel(11, 0)).toBe(0);
    expect(pixel(30, 0)).toBe(0);
    expect(pixel(6, 7)).toBe(0);
    for (let i = 0; i < 16; i++) frame();
    expect(pixel(6, 7)).toBe(14);
    frame({ action: true });
    expect(value('room_number')).toBe(1);
    expect(value('mode')).toBe(0);
  });

  it('loops the yard theme on its own audio channel', () => {
    const { frame, value } = boot();
    const notes = [];
    for (let i = 0; i <= 32 * 11; i++) {
      frame();
      if (i % 11 === 0) notes.push(value('SND2_NOTE'));
    }
    expect(notes.slice(0, 4)).toEqual([47, 54, 49, 54]);
    expect(notes[31]).toBe(0);
    expect(notes[32]).toBe(47);
  });

  it('requires fresh direction presses and autoplays the remaining rooms', () => {
    const { play, frame, value, enterCheat } = boot();
    play(routes[0]);
    enterCheat(cheatCombo.slice(0, 4));
    for (let i = 0; i < 8; i++) frame({ up: true });
    frame();
    frame({ action: true });
    expect(value('AUTOPLAY_STATE')).toBe(0);
    frame();
    enterCheat();
    expect(value('AUTOPLAY_STATE')).toBe(1);
    expect(value('room_number')).toBe(2);
    expect(value('player')).toBe(value('spawn'));
    expect(value('key_held')).toBe(0);
    for (let i = 0; i < 500 && value('mode') === 0; i++) frame();
    expect(value('mode')).toBe(2);
    expect(value('room_number')).toBe(4);
    expect(value('AUTOPLAY_STATE')).toBe(0);
  });

  it.each(['host', 'down'])('hands back the same position and key on %s takeover', (kind) => {
    const { cpu, address, value, frame, enterCheat } = boot();
    enterCheat();
    for (let i = 0; i < 80 && value('key_held') === 0; i++) frame();
    expect(value('key_held')).toBe(1);
    const position = value('player');
    if (kind === 'host') cpu.mem[address('AUTOPLAY_STATE')] = 2;
    frame({ down: kind === 'down' });
    expect(value('AUTOPLAY_STATE')).toBe(0);
    expect(value('player')).toBe(position);
    expect(value('key_held')).toBe(1);
    for (let i = 0; i < 10; i++) frame({ down: kind === 'down' });
    expect(value('key_held')).toBe(1);
    frame();
    for (let i = 0; i < 5; i++) frame({ right: true });
    expect(value('player')).not.toBe(position);
  });
});
