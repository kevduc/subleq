import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS } from './presets';

function boot() {
  const prog = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:maze-runner')!;
  const asm = assemble(prog.source, 4096);
  expect(asm.errors).toEqual([]);
  const cpu = new SubleqCPU({ memSize: 4096 });
  cpu.loadProgram(asm.words, true);
  for (let f = 0; f < 60; f++) cpu.runSlice(200_000); // past the start blink
  const v = cpu.layout.vramBase;
  const sym = (name: string) => cpu.mem[asm.symbols.get(name)!];
  return { cpu, v, sym };
}

/** BFS over the drawn maze from the runner to the exit; returns the moves. */
function solve(cpu: SubleqCPU, v: number): Array<'left' | 'right' | 'up' | 'down'> {
  const cells = Array.from(cpu.mem.slice(v, v + 1024));
  const start = cells.indexOf(10, 32); // skip the HUD row (its level pips are yellow too)
  const goal = cells.indexOf(11, 32);
  const prev = new Map<number, [number, 'left' | 'right' | 'up' | 'down']>();
  const queue = [start];
  const seen = new Set([start]);
  while (queue.length) {
    const at = queue.shift()!;
    if (at === goal) break;
    for (const [d, key] of [[-1, 'left'], [1, 'right'], [-32, 'up'], [32, 'down']] as const) {
      const next = at + d;
      if (next < 32 || next >= 1024 || seen.has(next) || cpu.mem[v + next] >= 12) continue;
      seen.add(next);
      prev.set(next, [at, key]);
      queue.push(next);
    }
  }
  const moves: Array<'left' | 'right' | 'up' | 'down'> = [];
  for (let at = goal; at !== start; at = prev.get(at)![0]) moves.unshift(prev.get(at)![1]);
  return moves;
}

describe('Maze Runner ROM', () => {
  it('draws the maze with the runner at the start, the exit, and a full time bar', () => {
    const { cpu, v } = boot();
    expect(cpu.mem[v + 2 * 32 + 1]).toBe(10); // runner
    expect(cpu.mem[v + 30 * 32 + 29]).toBe(11); // exit
    expect(Array.from(cpu.mem.slice(v + 32, v + 63)).every((c) => c === 13)).toBe(true); // top wall
    expect(cpu.mem[v + 32 + 31]).toBe(0); // column 31 is empty
    // level pips, bottom-right, level 1 at the bottom: magenta reached, navy ahead
    expect([27, 28, 29, 30, 31].map((y) => cpu.mem[v + y * 32 + 31])).toEqual([1, 1, 1, 1, 14]);
    expect(Array.from(cpu.mem.slice(v, v + 12)).every((c) => c === 12)).toBe(true); // 12 s bar
    expect(cpu.mem[v + 12]).toBe(0);
  });

  it('walls block, and following the shortest path clears level 1', () => {
    const { cpu, v, sym } = boot();
    const startP = sym('p');
    cpu.setInputs({ up: true }); // wall above the start
    for (let f = 0; f < 6; f++) cpu.runSlice(100_000);
    cpu.setInputs({ up: false });
    expect(sym('p')).toBe(startP);

    for (const key of solve(cpu, v)) {
      const before = sym('p');
      cpu.setInputs({ [key]: true });
      for (let f = 0; f < 6 && sym('p') === before; f++) cpu.runSlice(100_000);
      cpu.setInputs({ [key]: false });
      cpu.runSlice(100_000);
    }
    for (let f = 0; f < 120; f++) cpu.runSlice(200_000);
    expect(sym('level')).toBe(1);
    expect(cpu.mem[v + 2 * 32 + 1]).toBe(10); // level 2 loaded, runner back at the start
  });

  it('the clock waits for the first move, starts with a sound, and ticks audibly', () => {
    const { cpu, v, sym } = boot();
    for (let f = 0; f < 5 * 60; f++) cpu.runSlice(200_000);
    expect(sym('time_left')).toBe(12); // untouched while idle

    const firstMove = solve(cpu, v)[0];
    cpu.setInputs({ [firstMove]: true });
    cpu.runSlice(200_000);
    cpu.setInputs({ [firstMove]: false });
    expect(sym('SND2_NOTE')).toBe(59); // "go" note
    expect(sym('SND2_VOL')).toBeGreaterThan(0);

    let ticks = 0;
    for (let f = 0; f < 3 * 60 + 5; f++) {
      const before = sym('time_left');
      cpu.runSlice(200_000);
      if (sym('time_left') === before - 1) {
        ticks++;
        expect(sym('SND1_VOL')).toBeGreaterThan(0); // tick sound
      }
    }
    expect(ticks).toBe(3);
  });

  it('each level starts with the runner blinking 3 times, with a beep', () => {
    const prog = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:maze-runner')!;
    const asm = assemble(prog.source, 4096);
    const cpu = new SubleqCPU({ memSize: 4096 });
    cpu.loadProgram(asm.words, true);
    const start = cpu.layout.vramBase + 2 * 32 + 1;
    const states: number[] = [];
    let beeps = 0;
    for (let f = 0; f < 70; f++) {
      cpu.runSlice(200_000);
      const on = cpu.mem[start] === 10 ? 1 : 0;
      if (states[states.length - 1] !== on) {
        states.push(on);
        if (on && cpu.mem[asm.symbols.get('SND1_VOL')!] > 0) beeps++;
      }
    }
    expect(states).toEqual([1, 0, 1, 0, 1, 0, 1]); // 3 blinks, then stays
    expect(beeps).toBe(3);
  });

  it('marks where earlier attempts ran out of time, and keeps the marks visible', () => {
    const { cpu, v, sym } = boot();
    const path = solve(cpu, v);
    // walk 4 steps along the path, then let the clock run out
    for (const key of path.slice(0, 4)) {
      const before = sym('p');
      cpu.setInputs({ [key]: true });
      for (let f = 0; f < 6 && sym('p') === before; f++) cpu.runSlice(200_000);
      cpu.setInputs({ [key]: false });
    }
    const deathAt = sym('p');
    for (let f = 0; f < 15 * 60; f++) cpu.runSlice(200_000);
    expect(sym('death_n')).toBe(1);
    expect(cpu.mem[deathAt]).toBe(8); // crimson mark on the new attempt
    // walking over the mark and away does not erase it
    for (const key of path.slice(0, 6)) {
      const before = sym('p');
      cpu.setInputs({ [key]: true });
      for (let f = 0; f < 6 && sym('p') === before; f++) cpu.runSlice(200_000);
      cpu.setInputs({ [key]: false });
    }
    cpu.runSlice(200_000);
    expect(cpu.mem[deathAt]).toBe(8);
  });

  it('running out of time restarts the level', () => {
    const { cpu, v, sym } = boot();
    const firstMove = solve(cpu, v)[0];
    cpu.setInputs({ [firstMove]: true });
    cpu.runSlice(200_000);
    cpu.setInputs({ [firstMove]: false });
    for (let f = 0; f < 15 * 60; f++) cpu.runSlice(200_000);
    expect(cpu.fault).toBeNull();
    expect(sym('level')).toBe(0);
    expect(sym('time_left')).toBe(12); // reloaded, clock waiting again
    expect(sym('started')).toBe(0);
  });
});
