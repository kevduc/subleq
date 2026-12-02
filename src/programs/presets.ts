import breakoutAsm from './breakout.asm?raw';
import bouncerAsm from './bouncer.asm?raw';
import paletteAsm from './palette.asm?raw';
import fibonacciAsm from './fibonacci.asm?raw';
import faultDemoAsm from './faultDemo.asm?raw';

export interface ProgramEntry {
  id: string;
  name: string;
  description: string;
  source: string;
  builtIn: boolean;
  autoRun?: boolean;
  preferredMemSize?: number;
  updatedAt: number;
}

export const DEFAULT_PROGRAM_ID = 'preset:breakout';

export const BUILTIN_PROGRAMS: readonly ProgramEntry[] = [
  {
    id: 'preset:breakout',
    name: 'Breakout (SUBLEQ Arcade)',
    description:
      'Playable 32×32 Breakout clone in 100% SUBLEQ. Left/Right (A/D) moves paddle; Space/Up restarts after Win/Game Over. Your best score stays on the HUD in navy until a full reset; animated start, death and game over.',
    source: breakoutAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:bouncer',
    name: 'Interactive Prism Weaver',
    description:
      'Non-repeating Lissajous prism tapestry. Left/Right steers trajectory; hold Space/Up to pause motion.',
    source: bouncerAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:palette',
    name: 'Interactive 16-Color Plasma',
    description:
      'Animated 60Hz raster waves. Left reverses scroll, Right boosts speed, hold Space/Up to flip wave angle.',
    source: paletteAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:fibonacci',
    name: 'Interactive Fibonacci Bars',
    description:
      'Computes Fibonacci numbers & plots bars. Left/Right shifts bar colors; Space/Up triggers clean HALT (-1).',
    source: fibonacciAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:fault-demo',
    name: 'Interactive Fault Tester',
    description:
      'Trigger real CPU exceptions on demand: Left = Read-Only MMIO Write, Space/Up = Out-of-Bounds Read, Right = Invalid PC.',
    source: faultDemoAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
];
