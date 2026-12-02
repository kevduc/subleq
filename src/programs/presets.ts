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
    description: 'Classic brick breaker with music. Left/Right move the paddle; Space serves the ball.',
    source: breakoutAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:circuit-rover',
    name: 'Circuit Rover',
    category: 'Games',
    description: 'Maze chase: sweep up sparks, dodge the drones. Arrows steer; Space pauses.',
    source: circuitRoverAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:crate-pusher',
    name: 'Crate Pusher',
    category: 'Games',
    description: 'Box-pushing puzzle with 10 levels. Arrows walk and push; Space restarts the level.',
    source: sokobanAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:bouncer',
    name: 'Prism Weaver',
    category: 'Demos',
    description: 'Non-repeating Lissajous prism tapestry. Left/Right steer; hold Space to pause.',
    source: bouncerAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:palette',
    name: '16-Color Plasma',
    category: 'Demos',
    description: 'Animated 16-color raster waves. Left/Right change scroll; hold Space to flip the angle.',
    source: paletteAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:fibonacci',
    name: 'Fibonacci Explorer',
    category: 'Demos',
    description: 'Fibonacci numbers as pixel bars. Left/Right step through n; Space shows F(n-1) + F(n-2).',
    source: fibonacciAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:fault-demo',
    name: 'Fault Tester',
    category: 'Diagnostics',
    description: 'Trigger real CPU faults on demand: Left, Space and Right each raise a different one.',
    source: faultDemoAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
];
