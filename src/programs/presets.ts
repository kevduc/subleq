import breakoutAsm from './breakout.asm?raw';
import bouncerAsm from './bouncer.asm?raw';
import paletteAsm from './palette.asm?raw';
import fibonacciAsm from './fibonacci.asm?raw';
import faultDemoAsm from './faultDemo.asm?raw';
import circuitRoverAsm from './circuitRover.asm?raw';
import sokobanAsm from './sokoban.asm?raw';

export interface ProgramEntry {
  id: string;
  name: string;
  description: string;
  source: string;
  builtIn: boolean;
  autoRun?: boolean;
  preferredMemSize?: number;
  updatedAt: number;
  /** Section the built-in ROM is listed under in the Load dialog */
  category?: RomCategory;
  /** Smallest memory size (words) the ROM fits in; loading it raises a smaller setting to this */
  minMemSize?: number;
}

/** Memory size to use when loading `prog` given the current setting: never lowers it. */
export function memSizeForProgram(prog: ProgramEntry, currentMemSize: number): number {
  const wanted = prog.preferredMemSize ?? currentMemSize;
  return prog.minMemSize !== undefined ? Math.max(wanted, prog.minMemSize) : wanted;
}

/** Smallest memory size a built-in ROM is tested at: 4K, or its own minimum if larger */
export function smallestMemSizeFor(prog: ProgramEntry): number {
  return Math.max(4096, prog.minMemSize ?? 0);
}

export type RomCategory = 'Games' | 'Demos' | 'Diagnostics';
export const ROM_CATEGORIES: readonly RomCategory[] = ['Games', 'Demos', 'Diagnostics'];

export const DEFAULT_PROGRAM_ID = 'preset:breakout';

export const BUILTIN_PROGRAMS: readonly ProgramEntry[] = [
  {
    id: 'preset:breakout',
    name: 'Breakout',
    category: 'Games',
    minMemSize: 8192, // music, text and effects need ~3.4K words of program RAM
    description:
      'Playable 32×32 Breakout clone in 100% SUBLEQ, with music and sound effects. Left/Right (A/D) moves the paddle, Space serves the ball from the paddle and restarts after GAME OVER / YOU WIN. Best score stays on the HUD in navy until a full reset.',
    source: breakoutAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:circuit-rover',
    name: 'Circuit Rover',
    category: 'Games',
    description:
      'Steer a little rover through a circuit-board maze, sweeping up charge sparks while three security drones hunt you. Arrows/WASD steer (turns are buffered until the corridor allows them); Space/Enter pauses, and restarts after Game Over. Blinking overcharge cells make the drones vulnerable for a few seconds.',
    source: circuitRoverAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:crate-pusher',
    name: 'Crate Pusher',
    category: 'Games',
    description:
      'Warehouse box-pushing puzzle: shove every crate onto a goal across 10 original levels of rising difficulty. D-pad walks and pushes, Space restarts the level.',
    source: sokobanAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:bouncer',
    name: 'Prism Weaver',
    category: 'Demos',
    description:
      'Non-repeating Lissajous prism tapestry. Left/Right steers trajectory; hold Space to pause motion.',
    source: bouncerAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:palette',
    name: '16-Color Plasma',
    category: 'Demos',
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
    category: 'Demos',
    description:
      'Explore the Fibonacci sequence as an area of F(n) pixels: Left/Right step to the previous/next number (n = 1..15, up to 610), Space toggles stack mode showing F(n-1) (cyan) + F(n-2) (magenta) filling F(n).',
    source: fibonacciAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:fault-demo',
    name: 'Fault Tester',
    category: 'Diagnostics',
    description:
      'Trigger real CPU exceptions on demand from three hazard keycaps: Left = Read-Only MMIO Write, Space = Out-of-Bounds Read, Right = Invalid PC.',
    source: faultDemoAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
];
