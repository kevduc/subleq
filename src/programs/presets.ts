import breakoutAsm from './breakout.asm?raw';
import bouncerAsm from './bouncer.asm?raw';
import paletteAsm from './palette.asm?raw';
import fibonacciAsm from './fibonacci.asm?raw';
import faultDemoAsm from './faultDemo.asm?raw';
import circuitRoverAsm from './circuitRover.asm?raw';
import sokobanAsm from './sokoban.asm?raw';
import mazeRunnerAsm from './mazeRunner.asm?raw';
import beeGardenAsm from './beeGarden.asm?raw';
import snakeAsm from './snake.asm?raw';
import droneSiegeAsm from './droneSiege.asm?raw';
import riftRelayAsm from './riftRelay.asm?raw';
import { romDescription } from '../core/romMeta';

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

export type RomCategory = 'Tutorials' | 'Games' | 'Demos' | 'Diagnostics';
export const ROM_CATEGORIES: readonly RomCategory[] = ['Tutorials', 'Games', 'Demos', 'Diagnostics'];

export const DEFAULT_PROGRAM_ID = 'preset:breakout';

export const BUILTIN_PROGRAMS: readonly ProgramEntry[] = [
  {
    id: 'preset:bee-garden',
    name: 'Bee Garden',
    category: 'Tutorials',
    description: romDescription(beeGardenAsm),
    source: beeGardenAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:breakout',
    name: 'Breakout',
    category: 'Games',
    minMemSize: 8192, // music, text and effects need ~3.4K words of program RAM
    description: romDescription(breakoutAsm),
    source: breakoutAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:circuit-rover',
    name: 'Circuit Rover',
    category: 'Games',
    description: romDescription(circuitRoverAsm),
    source: circuitRoverAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:crate-pusher',
    name: 'Crate Pusher',
    category: 'Games',
    description: romDescription(sokobanAsm),
    source: sokobanAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:drone-siege',
    name: 'Drone Siege',
    category: 'Games',
    minMemSize: 8192,
    description: romDescription(droneSiegeAsm),
    source: droneSiegeAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:signal-steps',
    name: 'Rift Relay',
    category: 'Games',
    minMemSize: 16384, // the scrolling world uses a 96x64 scratch buffer
    description: romDescription(riftRelayAsm),
    source: riftRelayAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:snake',
    name: 'Snake',
    category: 'Games',
    description: romDescription(snakeAsm),
    source: snakeAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:maze-runner',
    name: 'Maze Runner',
    category: 'Games',
    description: romDescription(mazeRunnerAsm),
    source: mazeRunnerAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:bouncer',
    name: 'Prism Weaver',
    category: 'Demos',
    description: romDescription(bouncerAsm),
    source: bouncerAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:palette',
    name: '16-Color Plasma',
    category: 'Demos',
    description: romDescription(paletteAsm),
    source: paletteAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:fibonacci',
    name: 'Fibonacci Explorer',
    category: 'Demos',
    description: romDescription(fibonacciAsm),
    source: fibonacciAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:fault-demo',
    name: 'Fault Tester',
    category: 'Diagnostics',
    description: romDescription(faultDemoAsm),
    source: faultDemoAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
];
