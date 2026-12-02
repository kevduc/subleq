import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS } from './presets';

const source = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:fault-demo')!.source;

function boot(memSize = 4096, inputs = { action: false, left: false, right: false }) {
  const asm = assemble(source, memSize);
  const cpu = new SubleqCPU({ memSize });
  cpu.setInputs(inputs);
  cpu.loadProgram(asm.words, true);
  return cpu;
}

/** Runs `n` frames; every frame must end on a VBLANK (no fault, no halt). */
function runFrames(cpu: SubleqCPU, n: number) {
  for (let i = 0; i < n; i++) {
    expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
  }
}

function screen(cpu: SubleqCPU): number[][] {
  const base = cpu.layout.vramBase;
  return Array.from({ length: 32 }, (_, y) =>
    Array.from({ length: 32 }, (_, x) => cpu.mem[base + y * 32 + x] & 15),
  );
}

const KEYS = [
  { name: 'left', x: 2, accent: 9 },
  { name: 'action', x: 12, accent: 8 },
  { name: 'right', x: 22, accent: 14 },
] as const;
const KEY_Y = 20;

function keyPixels(s: number[][], x0: number) {
  return s.slice(KEY_Y, KEY_Y + 8).map((row) => row.slice(x0, x0 + 8));
}

describe('Fault Tester ROM', () => {
  it('triggers all 3 fault types on demand', () => {
    const faultDemo = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:fault-demo')!;
    const faultAsm = assemble(faultDemo.source, 4096);
    const cpu = new SubleqCPU({ memSize: 4096 });

    // 1. Action -> MEM_READ_OOB
    cpu.setInputs({ action: true, left: false, right: false });
    cpu.loadProgram(faultAsm.words, true);
    expect(cpu.runSlice(100_000).outcome).toBe('FAULT');
    expect(cpu.fault?.code).toBe('MEM_READ_OOB');

    // 2. Left -> MEM_WRITE_READONLY
    cpu.setInputs({ action: false, left: true, right: false });
    cpu.loadProgram(faultAsm.words, true);
    expect(cpu.runSlice(100_000).outcome).toBe('FAULT');
    expect(cpu.fault?.code).toBe('MEM_WRITE_READONLY');

    // 3. Right -> PC_OUT_OF_BOUNDS
    cpu.setInputs({ action: false, left: false, right: true });
    cpu.loadProgram(faultAsm.words, true);
    expect(cpu.runSlice(100_000).outcome).toBe('FAULT');
    expect(cpu.fault?.code).toBe('PC_OUT_OF_BOUNDS');
  });

  it.each([4096, 65_536, 262_144])('assembles and idles without faulting at %i words', (memSize) => {
    const cpu = boot(memSize);
    runFrames(cpu, 10);
    expect(cpu.status).toBe('RUNNING');
    expect(cpu.fault).toBeNull();
  });

  it('faults on input after idling for a while too', () => {
    const cases = [
      { inputs: { action: true, left: false, right: false }, code: 'MEM_READ_OOB' },
      { inputs: { action: false, left: true, right: false }, code: 'MEM_WRITE_READONLY' },
      { inputs: { action: false, left: false, right: true }, code: 'PC_OUT_OF_BOUNDS' },
    ];
    for (const { inputs, code } of cases) {
      const cpu = boot(65_536);
      runFrames(cpu, 45);
      cpu.setInputs(inputs);
      expect(cpu.runSlice(100_000).outcome).toBe('FAULT');
      expect(cpu.fault?.code).toBe(code);
    }
  });

  it('draws a mirror-symmetric idle screen on every frame of the animation cycle', () => {
    const cpu = boot();
    // One full animation cycle (6 tape phases x 6 frames, x2 for the "!" blink) and then some.
    for (let f = 0; f < 80; f++) {
      runFrames(cpu, 1);
      const s = screen(cpu);
      for (let y = 0; y < 32; y++) {
        for (let x = 0; x < 16; x++) {
          // Keycaps share one outline; only their glyph colours differ.
          const inKeys = y >= KEY_Y && y < KEY_Y + 8;
          const a = s[y][x];
          const b = s[y][31 - x];
          if (inKeys) expect(a !== 0, `key mask (${x},${y}) f${f}`).toBe(b !== 0);
          else expect(a, `pixel (${x},${y}) f${f}`).toBe(b);
        }
      }
    }
  });

  it('lays out tape, warning triangle and three keycaps within their bands', () => {
    const cpu = boot();
    runFrames(cpu, 3);
    const s = screen(cpu);

    // Hazard tape: rows 0-2 and 29-31 only use yellow/black, ~half yellow.
    for (const y of [0, 1, 2, 29, 30, 31]) {
      expect(s[y].every((c) => c === 0 || c === 10)).toBe(true);
      expect(s[y].filter((c) => c === 10).length).toBeGreaterThanOrEqual(14);
    }
    // Blank separator rows.
    for (const y of [3, 18, 19, 28]) expect(s[y].every((c) => c === 0)).toBe(true);

    // Warning triangle: yellow body with orange outline, centred at columns 15-16.
    expect(s[4].slice(15, 17)).toEqual([9, 9]);
    expect(s[4][14]).toBe(0);
    expect(s[17].slice(9, 23).every((c) => c === 9)).toBe(true);
    expect(s[17][8]).toBe(0);
    expect(s[13].slice(15, 17)).toEqual([10, 10]); // gap between "!" stem and dot
    for (let y = 4; y <= 17; y++) {
      const lit = s[y].map((c, x) => (c !== 0 ? x : -1)).filter((x) => x >= 0);
      expect(lit.every((x) => x >= 9 && x <= 22)).toBe(true);
      expect(s[y].every((c) => [0, 8, 9, 10].includes(c))).toBe(true);
    }

    // Keycaps: navy rounded body with the accent arrow; nothing between/around them.
    for (const { x, accent } of KEYS) {
      const k = keyPixels(s, x);
      expect([k[0][0], k[0][7], k[7][0], k[7][7]]).toEqual([0, 0, 0, 0]);
      expect(k[0].slice(1, 7).every((c) => c === 1)).toBe(true);
      expect(k.flat().filter((c) => c === accent).length).toBeGreaterThanOrEqual(16);
      expect(k.flat().every((c) => c === 0 || c === 1 || c === accent)).toBe(true);
    }
    for (let y = KEY_Y; y < KEY_Y + 8; y++) {
      for (const x of [0, 1, 10, 11, 20, 21, 30, 31]) expect(s[y][x]).toBe(0);
    }
    // Arrow directions: left key's arrow tip is on its left, right key's on its right.
    const left = keyPixels(s, 2);
    const right = keyPixels(s, 22);
    expect(left[3][1]).toBe(9);
    expect(left[1][1]).toBe(1);
    expect(right[3][6]).toBe(14);
    expect(right[1][6]).toBe(1);
    // The left and right keys are exact mirror images in shape.
    for (let r = 0; r < 8; r++) {
      for (let c = 0; c < 8; c++) expect(left[r][c] === 9).toBe(right[r][7 - c] === 14);
    }
  });

  it('draws a centred spacebar glyph (no up-arrow) on the Action key', () => {
    const cpu = boot();
    runFrames(cpu, 3);
    const action = keyPixels(screen(cpu), 12);
    const glyph = action.map((row) => row.map((c) => (c === 8 ? '#' : c === 1 ? '.' : ' ')).join(''));
    expect(glyph).toEqual([
      ' ...... ',
      '........',
      '.#....#.',
      '.#....#.',
      '.######.',
      '.######.',
      '........',
      ' ...... ',
    ]);
    // Exact left/right symmetry of the key itself.
    for (const row of action) expect(row).toEqual([...row].reverse());
  });

  it('animates while idle (tape scrolls, "!" blinks)', () => {
    const cpu = boot();
    runFrames(cpu, 2);
    const tape0 = screen(cpu)[0].join(',');
    const bangs = new Set<number>();
    const tapes = new Set<string>();
    for (let f = 0; f < 80; f++) {
      runFrames(cpu, 1);
      const s = screen(cpu);
      tapes.add(s[0].join(','));
      bangs.add(s[9][15]);
    }
    expect(tapes.size).toBe(6);
    expect(tapes.has(tape0)).toBe(true);
    expect([...bangs].sort()).toEqual([0, 8]);
  });

  it('lights up the pressed keycap in the frame its fault fires', () => {
    for (const [i, key] of KEYS.entries()) {
      const cpu = boot();
      runFrames(cpu, 5);
      cpu.setInputs({ left: key.name === 'left', action: key.name === 'action', right: key.name === 'right' });
      expect(cpu.runSlice(100_000).outcome).toBe('FAULT');
      const s = screen(cpu);
      const lit = keyPixels(s, key.x).flat();
      expect(lit.includes(1)).toBe(false); // navy body replaced by the accent
      expect(lit.filter((c) => c === 7).length).toBeGreaterThanOrEqual(16); // white arrow
      // The other two keys stay unlit.
      for (const [j, other] of KEYS.entries()) {
        if (j === i) continue;
        expect(keyPixels(s, other.x).flat().includes(7)).toBe(false);
      }
    }
  });

  it('ignores the Up / Down D-pad directions (they are not Action)', () => {
    const cpu = boot();
    cpu.setInputs({ up: true, down: true });
    runFrames(cpu, 120);
    expect(cpu.fault).toBeNull();
  });

  it('runs 600 frames with no input and never faults', () => {
    const cpu = boot(65_536);
    runFrames(cpu, 600);
    expect(cpu.status).toBe('RUNNING');
    expect(cpu.fault).toBeNull();
    expect(cpu.frames).toBe(600);
  });
});
