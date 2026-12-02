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
  const cheatKeys = ['left', 'right', 'left', 'right', 'up', 'up'] as const;
  const enterCheat = (frame: ReturnType<typeof boot>['frame']) => {
    for (const key of cheatKeys) {
      frame({ [key]: true });
      frame();
    }
    frame({ action: true });
  };

  it('turns the robot in its four-pixel hitbox and advances a jump every two frames', () => {
    const { get, pixel, move, frame } = boot();
    expect([pixel(3, 24), pixel(4, 24), pixel(3, 25), pixel(4, 25)]).toEqual([12, 15, 12, 12]);
    expect(pixel(2, 25)).toBe(1);
    expect(pixel(5, 25)).toBe(1);
    move('L');
    expect([pixel(2, 24), pixel(3, 24), pixel(2, 25), pixel(3, 25)]).toEqual([15, 12, 12, 12]);
    move('R');
    expect([pixel(3, 24), pixel(4, 24)]).toEqual([12, 15]);
    move('U');
    expect(get('py')).toBe(56);
    frame();
    expect(get('py')).toBe(56);
    frame();
    expect(get('py')).toBe(55);
  });

  it('draws and collects a key, then restores it after a fall', () => {
    const { cpu, address, get, pixel, move } = boot();
    expect(pixel(3, 25)).toBe(12);
    expect(get('cam_y')).toBe(32);
    const keyPixels = [[11, 23], [10, 24], [12, 24], [13, 24], [14, 24], [11, 25], [14, 25]] as const;
    expect(keyPixels.map(([x, y]) => pixel(x, y))).toEqual([9, 9, 10, 10, 10, 9, 9]);
    expect(pixel(11, 24)).toBe(1); // the hollow head
    for (let i = 0; i < 9; i++) {
      const before = get('cells');
      move('R');
      if (get('cells') > before) {
        expect([get('SND0_NOTE'), get('SND1_NOTE')]).toEqual([82, 63]);
        expect([get('SND0_LEN'), get('SND1_LEN')]).toEqual([2, 5]);
      }
    }
    expect(get('cells')).toBe(1);
    expect(pixel(0, 0)).toBe(11);
    const center = address('world') + 56 * 96 + 12;
    expect([-97, -2, 0, 1, 2, 95, 98].map((offset) => cpu.mem[center + offset])).toEqual(new Array(7).fill(0));
    for (let i = 0; i < 8; i++) move('R');
    expect(get('cam_x')).toBe(5);
    for (let i = 0; i < 5; i++) move('.');
    expect(get('px')).toBe(3);
    expect(get('cells')).toBe(0);
    expect(keyPixels.map(([x, y]) => pixel(x, y))).toEqual([9, 9, 10, 10, 10, 9, 9]);
    expect(cpu.mem[address('world') + 56 * 96 + 12]).toBe(10);
    expect(get('SND1_VOL')).toBeGreaterThan(0);
  });

  it('scrolls in all four directions and completes all six stations with distinct music', () => {
    const { cpu, address, get, pixel, frame, move } = boot();
    // J and K jump right and left. U jumps in place. A dot waits one tick.
    const routes = [
      'RRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRRRRRRRRR',
      'RRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRJRRRRRRRRR.R.JRRRRRRRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRR',
      'RRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRLLLLLLLLLLLKLLLLLLRRR.KLLLLLLLLLLLLLLLLLLLLKLLLLLLLRLLLLLLLLLLLKLLLLLLLLLLLR..KLLLLLLLLLLLLLLLLLLLLLL',
      'RRRRRRRRRRRRRRRRRRRRRJRRRRLL..RRRRRRRRRRRRRRRRRRRRRRRRRRRRRLRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRRRRLLLLLKLLLLLL.RRRJRRRRLLLLLLLJ.L.RRRRRRRRRJRR.RRRRRRR',
      'RRRRRRRRRRRJRRRRRRRRRRRRRRRRJRRRRRRRRRR..JRRRRRRRRRRRRRRJRRRRRRRRRRR.JRRRRRRRRRRLLL..JRRRRRRRRRRRRRKLLLLLLLLLLLLLLLLLLLLLLLLKLLLLLLLLLLLLLLLLLKLLLLLLLLLLLLLLLLLKLLLLLLLLLLLLLLLLKLLLLLLLLRRLLL',
      'RRRRRRRRRRRJRRRRRRRRRRRRRRRRRJRRRRRRRRRRR.L.JRRRRRRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRJRRRRRR..RRLLLLKLLLLLLLLLL.RULLLLLLLLLLLLLLLLLLLLLKLLLLLLLLLLLLL.KLLLLLLLLLLLLLLLKLLLLLLLLLLLLLLKLLLLLLLRLLLRRRRRRRRRRRRRRRRRRRJRRRR.RRRRRRRRRRRRRRRRRJRRRRRRRRRRRRRRRRRRRRJRRRRRRRRRR.L.JRRRRRRRRRRL.LJRRRRRRRRRRRL',
    ];
    const firstNotes = [40, 33, 37, 30, 35, 33];
    const tempos = [22, 18, 16, 25, 12, 14];
    const scrolling = new Set<string>();
    let checkedLiftColors = false;
    let checkedPortalColor = false;
    for (const [room, route] of routes.entries()) {
      expect(get('room')).toBe(room);
      const startEnemy = get('enemy_state');
      const portal = get('hatch');
      const portalFrame = [-192, -97, -95, -1, 1];
      expect(portalFrame.map((offset) => cpu.mem[portal + offset])).toEqual([30, 30, 30, 30, 30]);
      expect(cpu.mem[portal]).toBe(6);
      let portalOpened = false;
      if (room === 2) {
        const spike = address('world') + 45 * 96 + 61;
        expect([-96, -1, 0, 1].map((offset) => cpu.mem[spike + offset])).toEqual([13, 13, 13, 13]);
      }
      for (const [step, command] of [...route].entries()) {
        const x = get('cam_x');
        const y = get('cam_y');
        const playerX = get('px');
        const playerY = get('py');
        move(command);
        if (get('room') !== room) break;
        if (get('cells') === 3 && !portalOpened) {
          expect(cpu.mem[portal]).toBe(11);
          expect(portalFrame.map((offset) => cpu.mem[portal + offset])).toEqual([30, 30, 30, 30, 30]);
          portalOpened = true;
        }
        if (room === 0 && portalOpened && !checkedPortalColor) {
          const roofX = 93 - get('cam_x');
          const roofY = 46 - get('cam_y');
          if (roofX < 32 && roofY > 0 && roofY < 30) {
            expect(pixel(roofX, roofY)).toBe(14);
            expect(pixel(roofX, roofY + 2)).toBe(2);
            checkedPortalColor = true;
          }
        }
        expect(Math.abs(get('px') - playerX), `station ${room + 1}, tick ${step + 1}, from (${playerX}, ${playerY})`).toBeLessThanOrEqual(1);
        if (step === 0) {
          expect(get('SND2_NOTE')).toBe(firstNotes[room]);
          expect(get('music_tempo')).toBe(tempos[room]);
          expect(get('SND2_VOL')).toBe(3);
          if (room === 1) {
            const patrol = get('enemy_state');
            expect(patrol).toBe(startEnemy + 1);
            expect([0, 1, -96, -95].map((offset) => cpu.mem[patrol + offset])).toEqual([8, 8, 9, 9]);
          }
        }
        if (room === 2 && !checkedLiftColors) {
          const lift = cpu.mem[address('enemy_state') + 4] - address('world');
          const liftX = lift % 96 - get('cam_x');
          const liftY = Math.floor(lift / 96) - get('cam_y');
          if (liftX >= 0 && liftX < 31 && liftY > 1 && liftY < 32) {
            expect([pixel(liftX, liftY), pixel(liftX + 1, liftY)]).toEqual([3, 3]);
            expect([pixel(liftX, liftY - 1), pixel(liftX + 1, liftY - 1)]).toEqual([11, 11]);
            checkedLiftColors = true;
          }
        }
        if (get('cam_x') > x) scrolling.add('right');
        if (get('cam_x') < x) scrolling.add('left');
        if (get('cam_y') > y) scrolling.add('down');
        if (get('cam_y') < y) scrolling.add('up');
      }
      expect(get('room'), `station ${room + 1}, ended at (${get('px')}, ${get('py')}) with ${get('cells')} cells`).toBe(room + 1);
      expect(portalOpened).toBe(true);
      expect([get('SND0_NOTE'), get('SND1_NOTE')]).toEqual([52, 46]);
    }
    expect(scrolling).toEqual(new Set(['left', 'right', 'up', 'down']));
    expect(checkedLiftColors).toBe(true);
    expect(checkedPortalColor).toBe(true);
    expect([pixel(29, 0), pixel(30, 0), pixel(31, 0)]).toEqual([11, 11, 11]);
    expect(pixel(1, 6)).toBe(11); // WIN banner
    expect(pixel(16, 21)).toBe(15); // starting pose
    expect([pixel(7, 22), pixel(6, 23), pixel(8, 23), pixel(9, 23), pixel(10, 23), pixel(7, 24), pixel(10, 24)])
      .toEqual([9, 9, 10, 10, 10, 9, 9]);
    expect(pixel(6, 26)).toBe(0); // clear lower part of the screen
    expect(get('SND2_NOTE')).toBe(57);
    expect(get('SND2_VOL')).toBe(6);
    frame({ left: true });
    expect([get('SND0_NOTE'), get('SND1_NOTE')]).toEqual([54, 44]);
    for (let f = 0; f < 6; f++) frame();
    expect(get('room')).toBe(6);
    expect(pixel(16, 21)).toBe(0); // previous pose erased
    expect(pixel(16, 19)).toBe(15); // robot hops
    expect(pixel(7, 21)).toBe(9); // the key bobs alongside the robot
    expect(pixel(10, 24)).toBe(0);
    expect(get('SND2_NOTE')).toBe(61);
    for (let f = 0; f < 70; f++) frame();
    expect(get('win_finished')).toBe(1);
    expect(get('SND2_VOL')).toBe(0);
    expect(pixel(16, 21)).toBe(15); // settled pose
    frame({ action: true });
    expect(get('room')).toBe(0);
    expect(pixel(3, 25)).toBe(12);
  });

  it('uses the shared cheat combo and autoplays through the win screen', () => {
    const { get, frame, pixel } = boot();
    enterCheat(frame);
    expect(get('bot')).toBe(1);
    for (let f = 0; f < 2600 && get('room') < 6; f++) frame();
    expect(get('room')).toBe(6);
    expect(get('bot')).toBe(0);
    expect(pixel(1, 6)).toBe(11);
  });

  it('loops the station music through its rest and back to the first note', () => {
    const { get, frame } = boot();
    frame();
    expect(get('SND2_NOTE')).toBe(40);
    for (let f = 0; f < 22 * 15; f++) frame();
    expect(get('SND2_VOL')).toBe(0);
    for (let f = 0; f < 22; f++) frame();
    expect(get('SND2_NOTE')).toBe(40);
    expect(get('SND2_VOL')).toBe(3);
  });

  it('hands the current board back to the player when autoplay is interrupted', () => {
    const { cpu, address, get, frame, move } = boot();
    enterCheat(frame);
    for (let i = 0; i < 12; i++) move('.');
    expect(get('cells')).toBe(1);
    const x = get('px');
    cpu.mem[address('AUTOPLAY_STATE')] = 2;
    frame();
    expect(get('bot')).toBe(0);
    expect(get('px')).toBe(x);
    expect(get('cells')).toBe(1);
    move('L');
    expect(get('px')).toBe(x - 1);
  });
});
