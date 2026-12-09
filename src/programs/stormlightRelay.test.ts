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

function boot() {
  const preset = BUILTIN_PROGRAMS.find(({ id }) => id === 'preset:stormlight-relay')!;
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
    for (let i = 0; i < 6; i++) {
      frame({
        left: action.includes('L'), right: action.includes('R'),
        up: action.includes('U'), down: action.includes('D'), action: action.includes('J'),
      });
    }
  };
  const play = (route: string) => route.split(' ').forEach(tick);
  frame();
  return { value, pixel, frame, tick, play };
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
});
