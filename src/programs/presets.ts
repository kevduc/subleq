import breakoutAsm from './breakout.asm?raw';
import bouncerAsm from './bouncer.asm?raw';
import paletteAsm from './palette.asm?raw';
import fibonacciAsm from './fibonacci.asm?raw';
import faultDemoAsm from './faultDemo.asm?raw';
import circuitRoverAsm from './circuitRover.asm?raw';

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
      'Playable 32×32 Breakout clone in 100% SUBLEQ. Left/Right (A/D) moves paddle; Space restarts after Win/Game Over. Best score stays on the HUD in navy until a full reset; animated, with sound effects.',
    source: breakoutAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:circuit-rover',
    name: 'Circuit Rover (Maze Chase)',
    description:
      'Steer a little rover through a circuit-board maze, sweeping up charge sparks while three security drones hunt you. Arrows/WASD steer (turns are buffered until the corridor allows them); Space/Enter pauses, and restarts after Game Over. Blinking overcharge cells make the drones vulnerable for a few seconds.',
    source: circuitRoverAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:bouncer',
    name: 'Interactive Prism Weaver',
    description:
      'Non-repeating Lissajous prism tapestry. Left/Right steers trajectory; hold Space to pause motion.',
    source: bouncerAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:palette',
    name: 'Interactive 16-Color Plasma',
    description:
      'Animated 60Hz raster waves. Left reverses scroll, Right boosts speed, hold Space to flip wave angle.',
    source: paletteAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:fibonacci',
    name: 'Fibonacci Explorer',
    description:
      'Explore the Fibonacci sequence as an area of F(n) pixels: Left/Right step to the previous/next number (n = 1..15, up to 610), Space toggles stack mode showing F(n-1) (cyan) + F(n-2) (magenta) filling F(n).',
    source: fibonacciAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:fault-demo',
    name: 'Interactive Fault Tester',
    description:
      'Trigger real CPU exceptions on demand from three hazard keycaps: Left = Read-Only MMIO Write, Space = Out-of-Bounds Read, Right = Invalid PC.',
    source: faultDemoAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
];
