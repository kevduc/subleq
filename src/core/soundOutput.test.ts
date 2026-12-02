import { describe, expect, it } from 'vitest';
import { computeMemoryMap, soundRegAddr } from './memoryMap';
import { noteToFrequency, readSoundChannels } from './soundOutput';

describe('sound chip decoding', () => {
  it('maps piano key numbers to frequencies', () => {
    expect(noteToFrequency(49)).toBeCloseTo(440);
    expect(noteToFrequency(1)).toBeCloseTo(27.5);
    expect(noteToFrequency(61)).toBeCloseTo(880);
    for (const bad of [0, -5, 89, 1000]) expect(noteToFrequency(bad)).toBeNull();
  });

  it('decodes channel registers, clamping volume and muting invalid notes', () => {
    const layout = computeMemoryMap(4096);
    const mem = new Int32Array(4096);
    mem[soundRegAddr(layout, 0, 'NOTE')] = 49;
    mem[soundRegAddr(layout, 0, 'VOL')] = 15;
    mem[soundRegAddr(layout, 1, 'NOTE')] = 40;
    mem[soundRegAddr(layout, 1, 'VOL')] = 99;
    mem[soundRegAddr(layout, 2, 'NOTE')] = 0;
    mem[soundRegAddr(layout, 2, 'VOL')] = 15;
    const ch = readSoundChannels(mem, layout);
    expect(ch[0].frequency).toBeCloseTo(440);
    expect(ch[0].level).toBe(1);
    expect(ch[1].level).toBe(1);
    expect(ch[2]).toEqual({ frequency: null, level: 0 });
  });

  it('keeps all sound and input registers inside the 16-word MMIO block', () => {
    const l = computeMemoryMap(65536);
    const addrs = [l.inLeftAddr, l.inRightAddr, l.inActionAddr, l.inRandomAddr, l.syncVblankAddr, l.inUpAddr, l.inDownAddr];
    for (let c = 0; c < 3; c++) for (const r of ['NOTE', 'VOL', 'LEN'] as const) addrs.push(soundRegAddr(l, c, r));
    expect(new Set(addrs).size).toBe(addrs.length);
    for (const a of addrs) {
      expect(a).toBeGreaterThanOrEqual(l.mmioBase);
      expect(a).toBeLessThanOrEqual(l.mmioEnd);
    }
  });
});
