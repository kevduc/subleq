import { MemoryMapLayout, SOUND_CHANNELS, soundRegAddr } from './memoryMap';

/** Highest valid NOTE value: piano key numbering, 1 = A0 (27.5 Hz), 49 = A4 (440 Hz), 88 = C8. */
export const MAX_NOTE = 88;
export const MAX_VOLUME = 15;

/** Frequency in Hz of a NOTE register value, or null when the value is not a playable note. */
export function noteToFrequency(note: number): number | null {
  if (!Number.isInteger(note) || note < 1 || note > MAX_NOTE) return null;
  return 440 * Math.pow(2, (note - 49) / 12);
}

export interface ChannelState {
  frequency: number | null;
  /** 0..1 */
  level: number;
}

/** Decodes the sound chip registers into what each channel should be playing. */
export function readSoundChannels(mem: Int32Array, layout: MemoryMapLayout): ChannelState[] {
  const out: ChannelState[] = [];
  for (let ch = 0; ch < SOUND_CHANNELS; ch++) {
    const frequency = noteToFrequency(mem[soundRegAddr(layout, ch, 'NOTE')]);
    const vol = Math.max(0, Math.min(MAX_VOLUME, mem[soundRegAddr(layout, ch, 'VOL')]));
    out.push({ frequency, level: frequency === null ? 0 : vol / MAX_VOLUME });
  }
  return out;
}

const CHANNEL_GAIN = 0.07; // square waves are loud; 3 channels at full volume stay well below clipping
const SMOOTHING_S = 0.004; // short ramps avoid clicks when registers change

/**
 * Web Audio backend for the emulated sound chip: one square-wave oscillator per channel.
 * Browsers only allow audio after a user gesture, so `unlock()` must be called from one.
 */
export class SoundOutput {
  private ctx: AudioContext | null = null;
  private master: GainNode | null = null;
  private oscillators: OscillatorNode[] = [];
  private gains: GainNode[] = [];
  private muted = false;

  unlock(): void {
    if (typeof window === 'undefined') return;
    if (!this.ctx) {
      const Ctor =
        window.AudioContext ??
        (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
      if (!Ctor) return;
      const ctx = new Ctor();
      const master = ctx.createGain();
      master.gain.value = this.muted ? 0 : 1;
      master.connect(ctx.destination);
      for (let ch = 0; ch < SOUND_CHANNELS; ch++) {
        const osc = ctx.createOscillator();
        osc.type = 'square';
        const gain = ctx.createGain();
        gain.gain.value = 0;
        osc.connect(gain).connect(master);
        osc.start();
        this.oscillators.push(osc);
        this.gains.push(gain);
      }
      this.ctx = ctx;
      this.master = master;
    }
    if (this.ctx.state === 'suspended') void this.ctx.resume().catch(() => {});
  }

  setMuted(muted: boolean): void {
    this.muted = muted;
    if (this.ctx && this.master) {
      this.master.gain.setTargetAtTime(muted ? 0 : 1, this.ctx.currentTime, SMOOTHING_S);
    }
  }

  /** Apply the current register values (call once per rendered frame). */
  update(channels: ChannelState[]): void {
    if (!this.ctx) return;
    const t = this.ctx.currentTime;
    channels.forEach((state, ch) => {
      const osc = this.oscillators[ch];
      const gain = this.gains[ch];
      if (!osc || !gain) return;
      if (state.frequency !== null) osc.frequency.setTargetAtTime(state.frequency, t, SMOOTHING_S);
      gain.gain.setTargetAtTime(state.level * CHANNEL_GAIN, t, SMOOTHING_S);
    });
  }

  silence(): void {
    this.update(Array.from({ length: SOUND_CHANNELS }, () => ({ frequency: null, level: 0 })));
  }
}
