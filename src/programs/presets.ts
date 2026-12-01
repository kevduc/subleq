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
      'Playable 32x32 Breakout clone written in 100% single-instruction SUBLEQ. Use Left/Right or A/D to move the paddle.',
    source: breakoutAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:bouncer',
    name: 'Bouncing Prism Trail',
    description:
      'Compact, easy-to-edit SUBLEQ graphics loop that bounces a color-cycling pixel across the display.',
    source: bouncerAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:palette',
    name: '16-Color Raster Plasma',
    description:
      'Streams animated diagonal color bars across all 1,024 VRAM cells synced to 60Hz VBlank.',
    source: paletteAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:fibonacci',
    name: 'Visual Fibonacci Bars',
    description:
      'Computes Fibonacci numbers in RAM, plots proportional color bars on screen, and halts cleanly (-1).',
    source: fibonacciAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:fault-demo',
    name: 'Memory Fault Diagnostic Demo',
    description:
      'Draws a warning bar and triggers an intentional out-of-bounds read (A=9,999,999) to showcase fault reporting.',
    source: faultDemoAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
];
