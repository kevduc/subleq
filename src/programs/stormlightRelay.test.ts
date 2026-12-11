import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { InputState, SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS, smallestMemSizeFor } from './presets';
import source from './stormlightRelay.asm?raw';

// Each token supplies simultaneous directions or Jump (J) for one movement tick.
const towerRoutes = [
  'U U R JR U L L R R R R R R JR R R U U UR JR U U U U L JL L L L JL U L L L L',
  'JL U R U U JL U L L JL L L L L JL U L L R R R R JR R R R JR U R R',
  'JR L L JL L U UL L R R R JR U R R R R R R R L L L L JL L L L L L',
];
const combo = ['left', 'right', 'left', 'right', 'up', 'up', 'action'] as const;

function boot() {
  const preset = BUILTIN_PROGRAMS.find(({ id }) => id === 'preset:stormlight-relay')!;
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
    for (let i = 0; i < 6; i++) {
      frame({
        left: action.includes('L'), right: action.includes('R'),
        up: action.includes('U'), down: action.includes('D'), action: action.includes('J'),
      });
    }
  };
  const play = (route: string) => route.split(' ').forEach(tick);
  const enterCheat = () => {
    for (const key of combo) {
      frame({ [key]: true });
      frame();
    }
  };
  frame();
  return { cpu, address, value, pixel, frame, tick, play, enterCheat };
}

describe('Stormlight Ascent ROM', () => {
  it('draws and climbs ladders, and moves its sparks along a deck', () => {
    const { value, pixel, play } = boot();
    expect(value('player')).toBe(194);
    expect(pixel(4, 27)).toBe(12);
    expect(pixel(8, 23)).toBe(6);
    play('R R U U');
    expect(value('player')).toBe(164);
    expect(value('spark_a')).toBe(151);
    play('D');
    expect(value('player')).toBe(180);
    play('U U');
    expect(value('player')).toBe(148);
  });

  it('turns the courier with horizontal travel and shows different ladder poses', () => {
    const { pixel, play } = boot();
    play('L');
    expect([pixel(2, 27), pixel(3, 27)]).toEqual([7, 12]);
    play('R');
    expect([pixel(4, 27), pixel(5, 27)]).toEqual([12, 7]);
    play('R R U');
    expect([pixel(8, 25), pixel(9, 25)]).toEqual([12, 12]);
    play('D');
    expect([pixel(8, 27), pixel(9, 27)]).toEqual([7, 7]);
  });

  it('retries the same tower after a shock and resets the relay after three', () => {
    const { value, frame, play, tick } = boot();
    for (const remaining of [2, 1, 0]) {
      play('R R U U U R R');
      for (let i = 0; i < 40 && value('mode') === 0; i++) tick('W');
      expect(value('mode')).toBe(remaining ? 1 : 2);
      expect(value('lives')).toBe(remaining);
      frame({ action: true });
      expect(value('tower')).toBe(1);
      expect(value('player')).toBe(194);
      expect(value('lives')).toBe(remaining || 3);
    }
  });

  it('can light all three towers and animates the final beacon', () => {
    const { value, pixel, frame, play } = boot();
    for (const [i, route] of towerRoutes.entries()) {
      expect(value('tower')).toBe(i + 1);
      play(route);
      expect(value('lives')).toBe(3);
    }
    expect(value('mode')).toBe(3);
    expect(value('SND2_NOTE')).toBe(83);
    expect(pixel(14, 7)).toBe(12);
    for (let i = 0; i < 16; i++) frame();
    expect(pixel(14, 7)).toBe(10);
    frame({ action: true });
    expect(value('mode')).toBe(0);
    expect(value('tower')).toBe(1);
  });

  it('requires two separate Up presses and autoplays all three towers', () => {
    const { enterCheat, frame, value, pixel } = boot();
    for (const key of combo.slice(0, 4)) {
      frame({ [key]: true });
      frame();
    }
    frame({ up: true });
    frame({ up: true });
    frame({ action: true });
    expect(value('AUTOPLAY_STATE')).toBe(0);
    frame();
    enterCheat();
    expect(value('AUTOPLAY_STATE')).toBe(1);
    expect(pixel(31, 0)).toBe(12);
    for (let i = 0; i < 700 && value('mode') === 0; i++) frame();
    expect(value('mode')).toBe(3);
    expect(value('tower')).toBe(3);
    expect(value('lives')).toBe(3);
    expect(value('AUTOPLAY_STATE')).toBe(0);
  });

  it.each(['host', 'left'])('takes over with %s input without resetting the current tower', (kind) => {
    const { cpu, address, enterCheat, frame, play, value, pixel } = boot();
    play(towerRoutes[0]);
    enterCheat();
    expect(value('tower')).toBe(2);
    expect(value('player')).toBe(value('spawn'));
    for (let i = 0; i < 180 && value('fuse_b') === 0; i++) frame();
    expect(value('fuse_b')).toBe(1);
    const position = value('player');
    if (kind === 'host') cpu.mem[address('AUTOPLAY_STATE')] = 2;
    frame({ left: kind === 'left' });
    expect(value('AUTOPLAY_STATE')).toBe(0);
    expect(value('tower')).toBe(2);
    expect(value('player')).toBe(position);
    expect(value('fuse_b')).toBe(1);
    expect(pixel(31, 0)).toBe(0);
  });
});
