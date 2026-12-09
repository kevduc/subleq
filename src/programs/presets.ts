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
import lanternLodeAsm from './lanternLode.asm?raw';
import switchyardSprintAsm from './switchyardSprint.asm?raw';
import stormlightRelayAsm from './stormlightRelay.asm?raw';
import gravityLabAsm from './gravityLab.asm?raw';
import lifeLabAsm from './lifeLab.asm?raw';
import { romDescription, romTitle } from '../core/romMeta';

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
    name: romTitle(beeGardenAsm),
    category: 'Tutorials',
    description: romDescription(beeGardenAsm),
    source: beeGardenAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:breakout',
    name: romTitle(breakoutAsm),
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
    name: romTitle(circuitRoverAsm),
    category: 'Games',
    description: romDescription(circuitRoverAsm),
    source: circuitRoverAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:crate-pusher',
    name: romTitle(sokobanAsm),
    category: 'Games',
    description: romDescription(sokobanAsm),
    source: sokobanAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:drone-siege',
    name: romTitle(droneSiegeAsm),
    category: 'Games',
    minMemSize: 8192,
    description: romDescription(droneSiegeAsm),
    source: droneSiegeAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:lantern-lode',
    name: romTitle(lanternLodeAsm),
    category: 'Games',
    minMemSize: 8192,
    description: romDescription(lanternLodeAsm),
    source: lanternLodeAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:signal-steps',
    name: romTitle(riftRelayAsm),
    category: 'Games',
    minMemSize: 16384, // the scrolling world uses a 96x64 scratch buffer
    description: romDescription(riftRelayAsm),
    source: riftRelayAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:switchyard-sprint',
    name: romTitle(switchyardSprintAsm),
    category: 'Games',
    minMemSize: 8192,
    description: romDescription(switchyardSprintAsm),
    source: switchyardSprintAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:stormlight-relay',
    name: romTitle(stormlightRelayAsm),
    category: 'Games',
    minMemSize: 8192,
    description: romDescription(stormlightRelayAsm),
    source: stormlightRelayAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:snake',
    name: romTitle(snakeAsm),
    category: 'Games',
    description: romDescription(snakeAsm),
    source: snakeAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:maze-runner',
    name: romTitle(mazeRunnerAsm),
    category: 'Games',
    description: romDescription(mazeRunnerAsm),
    source: mazeRunnerAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:bouncer',
    name: romTitle(bouncerAsm),
    category: 'Demos',
    description: romDescription(bouncerAsm),
    source: bouncerAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:palette',
    name: romTitle(paletteAsm),
    category: 'Demos',
    description: romDescription(paletteAsm),
    source: paletteAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:fibonacci',
    name: romTitle(fibonacciAsm),
    category: 'Demos',
    description: romDescription(fibonacciAsm),
    source: fibonacciAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:gravity-lab',
    name: romTitle(gravityLabAsm),
    category: 'Demos',
    description: romDescription(gravityLabAsm),
    source: gravityLabAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:life-lab',
    name: romTitle(lifeLabAsm),
    category: 'Demos',
    minMemSize: 4096,
    description: romDescription(lifeLabAsm),
    source: lifeLabAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
  {
    id: 'preset:fault-demo',
    name: romTitle(faultDemoAsm),
    category: 'Diagnostics',
    description: romDescription(faultDemoAsm),
    source: faultDemoAsm,
    builtIn: true,
    autoRun: true,
    updatedAt: 0,
  },
];
