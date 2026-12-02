import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS } from './presets';

function boot() {
  const prog = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:drone-siege')!;
  const asm = assemble(prog.source, 65536);
  expect(asm.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize: 65536 });
  cpu.loadProgram(asm.words, true);
  cpu.runSlice(200_000);
  const v = cpu.layout.vramBase;
  const addr = (name: string) => asm.symbols.get(name)!;
  const sym = (name: string) => cpu.mem[addr(name)];
  const set = (name: string, value: number) => (cpu.mem[addr(name)] = value);
  const frames = (n: number) => {
    for (let f = 0; f < n; f++) expect(cpu.runSlice(200_000).outcome).toBe('VBLANK');
  };
  const pixels = (color: number) => Array.from(cpu.mem.slice(v, v + 1024)).filter((c) => c === color).length;
  const fire = () => {
    cpu.setInputs({ action: true });
    frames(1);
    cpu.setInputs({ action: false });
  };
  return { cpu, v, sym, set, frames, pixels, fire };
}

describe('Drone Siege ROM', () => {
  it('starts with a full formation, the ship and 3 lives', () => {
    const { sym, pixels } = boot();
    expect(sym('alive_n')).toBe(24);
    for (const c of [8, 9, 4, 3]) expect(pixels(c)).toBe(6 * 3); // 6 drones x 3 pixels per row
    expect(sym('lives')).toBe(3);
  });

  it('a shot from under a drone destroys it and scores', () => {
    const { sym, set, frames, fire } = boot();
    set('ftimer', 10_000); // hold the formation still
    set('shipx', sym('fx') + 5 * 2); // under column 2 (the tip lines up with the drone's middle)
    fire();
    frames(40);
    expect(sym('score')).toBe(1);
    expect(sym('alive_n')).toBe(23);
    expect(sym('shot_on')).toBe(0);
  });

  it('a bomb on the ship costs a life', () => {
    const { sym, set, frames } = boot();
    set('ftimer', 10_000);
    set('bomb_timer', 10_000); // no random bombs
    set('bomb_on', 1);
    set('bomb_wait', 0);
    set('bx', sym('shipx') + 1);
    set('by', 26);
    frames(60);
    expect(sym('lives')).toBe(2);
  });

  it('barriers stop bombs and player shots, losing one tile per hit', () => {
    const { cpu, v, sym, set, frames, fire, pixels } = boot();
    const tile = (y: number) => cpu.mem[v + y * 32 + 15];
    expect(pixels(13)).toBe(30);
    set('ftimer', 10_000);
    set('bomb_on', 1);
    set('bomb_wait', 0);
    set('bx', 15);
    set('by', 23);
    frames(1);
    expect(sym('bomb_on')).toBe(0);
    expect(sym('lives')).toBe(3);
    expect(tile(24)).toBe(0);
    expect(tile(25)).toBe(13);

    fire();
    frames(3);
    expect(sym('shot_on')).toBe(0);
    expect(sym('alive_n')).toBe(24);
    expect(tile(25)).toBe(0);
    expect(pixels(13)).toBe(28);
  });

  it('destroying the last drone brings a new, faster wave', () => {
    const { cpu, v, sym, set, frames, fire, pixels } = boot();
    expect(sym('fstep')).toBe(27); // first wave: 3 + 24 drones
    set('ftimer', 10_000);
    cpu.mem[v + 24 * 32 + 5] = 0;
    // leave only the bottom drone of column 0
    const asm = assemble(BUILTIN_PROGRAMS.find((p) => p.id === 'preset:drone-siege')!.source, 65536);
    const aliveAddr = asm.symbols.get('alive')!;
    for (let i = 0; i < 24; i++) cpu.mem[aliveAddr + i] = i === 18 ? 1 : 0;
    set('alive_n', 1);
    set('shipx', sym('fx'));
    fire();
    frames(80);
    expect(sym('alive_n')).toBe(24); // new wave
    expect(sym('wave')).toBe(1);
    expect(sym('fstep')).toBe(25); // 3 + 24 - 2 per wave: faster
    expect(pixels(13)).toBe(30);
  });

  it('never faults under long random play', () => {
    const { cpu, frames } = boot();
    let seed = 11;
    const rand = () => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff);
    for (let f = 0; f < 4000; f++) {
      if (f % 4 === 0) cpu.setInputs({ left: rand() < 0.4, right: rand() < 0.4, action: rand() < 0.5 });
      frames(1);
    }
  });
});
