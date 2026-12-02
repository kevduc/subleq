import {
  DEFAULT_MEM_SIZE,
  MemoryMapLayout,
  computeMemoryMap,
  formatHexAddr,
  isReadOnlyMmio,
  SOUND_CHANNELS,
  soundRegAddr,
} from './memoryMap';

export type CpuStatus = 'PAUSED' | 'RUNNING' | 'HALTED' | 'FAULT';

export type CpuFaultCode =
  | 'PC_OUT_OF_BOUNDS'
  | 'MEM_READ_OOB'
  | 'MEM_WRITE_OOB'
  | 'MEM_WRITE_READONLY'
  | 'CYCLE_WATCHDOG';

export interface CpuFault {
  code: CpuFaultCode;
  title: string;
  message: string;
  pc: number;
  instruction: [number, number, number] | null;
  badAddress?: number;
  operandName?: 'PC' | 'A' | 'B' | 'C';
  cycle: number;
}

export interface InputState {
  left: boolean;
  right: boolean;
  up: boolean;
  down: boolean;
  action: boolean;
}

export interface CpuOptions {
  memSize?: number;
  strictReadOnlyMmio?: boolean;
  /** Treat out-of-bounds operand A reads as zero instead of faulting. */
  zeroOnOutOfBoundsRead?: boolean;
  /** Fault if this many consecutive cycles execute without hitting SYNC_VBLANK (0 = disabled). */
  watchdogCycles?: number;
  rngSeed?: number;
}

export type StepOutcome = 'CONTINUE' | 'VBLANK' | 'HALTED' | 'FAULT';

export interface FrameRunResult {
  executed: number;
  outcome: StepOutcome;
}

export class SubleqCPU {
  public mem: Int32Array;
  public layout: MemoryMapLayout;
  public pc = 0;
  public cycles = 0;
  public frames = 0;
  public status: CpuStatus = 'PAUSED';
  public fault: CpuFault | null = null;
  public lastWrittenAddr: number | null = null;
  public strictReadOnlyMmio: boolean;
  public zeroOnOutOfBoundsRead: boolean;
  public watchdogCycles: number;

  private initialImage: Int32Array;
  private cyclesSinceVblank = 0;
  private rngState: number;
  private inputs: InputState = { left: false, right: false, up: false, down: false, action: false };
  /** Tracks the cycle number of the most recent write per address for UI highlighting. */
  public writeCycleStamp: Uint32Array;

  constructor(options: CpuOptions = {}) {
    const memSize = options.memSize ?? DEFAULT_MEM_SIZE;
    this.layout = computeMemoryMap(memSize);
    this.mem = new Int32Array(memSize);
    this.initialImage = new Int32Array(0);
    this.writeCycleStamp = new Uint32Array(memSize);
    this.strictReadOnlyMmio = options.strictReadOnlyMmio ?? true;
    this.zeroOnOutOfBoundsRead = options.zeroOnOutOfBoundsRead ?? false;
    this.watchdogCycles = options.watchdogCycles ?? 0;
    this.rngState = (options.rngSeed ?? 0x13579bdf) >>> 0 || 1;
    this.syncInputRegisters();
    this.refreshRandomRegister();
  }

  private nextRandom15(): number {
    let x = this.rngState;
    x ^= x << 13;
    x ^= x >>> 17;
    x ^= x << 5;
    this.rngState = x >>> 0 || 1;
    return (this.rngState & 0x7fff);
  }

  private refreshRandomRegister(): void {
    this.mem[this.layout.inRandomAddr] = this.nextRandom15();
  }

  private syncInputRegisters(): void {
    this.mem[this.layout.inLeftAddr] = this.inputs.left ? 1 : 0;
    this.mem[this.layout.inRightAddr] = this.inputs.right ? 1 : 0;
    this.mem[this.layout.inActionAddr] = this.inputs.action ? 1 : 0;
    this.mem[this.layout.inUpAddr] = this.inputs.up ? 1 : 0;
    this.mem[this.layout.inDownAddr] = this.inputs.down ? 1 : 0;
  }

  /**
   * Sound chip length counters: once per frame, each channel with LEN > 0 counts down and
   * silences itself (VOL = 0) when it reaches 0. LEN = 0 means the tone holds until changed.
   */
  private tickSoundLengths(): void {
    for (let ch = 0; ch < SOUND_CHANNELS; ch++) {
      const lenAddr = soundRegAddr(this.layout, ch, 'LEN');
      const len = this.mem[lenAddr];
      if (len > 0) {
        this.mem[lenAddr] = len - 1;
        if (len === 1) this.mem[soundRegAddr(this.layout, ch, 'VOL')] = 0;
      }
    }
  }

  public setInputs(next: Partial<InputState>): void {
    if (next.left !== undefined) this.inputs.left = next.left;
    if (next.right !== undefined) this.inputs.right = next.right;
    if (next.action !== undefined) this.inputs.action = next.action;
    if (next.up !== undefined) this.inputs.up = next.up;
    if (next.down !== undefined) this.inputs.down = next.down;
    this.syncInputRegisters();
  }

  public getInputs(): InputState {
    return { ...this.inputs };
  }

  public loadProgram(words: ArrayLike<number>, autoStart = false): void {
    if (words.length > this.layout.programCapacity) {
      throw new RangeError(
        `Program size (${words.length.toLocaleString()} words) exceeds available Program RAM (${this.layout.programCapacity.toLocaleString()} words).`
      );
    }
    this.initialImage = new Int32Array(words.length);
    for (let i = 0; i < words.length; i++) {
      this.initialImage[i] = words[i] | 0;
    }
    this.reset(autoStart);
  }

  public reset(autoStart = false): void {
    this.mem.fill(0);
    this.writeCycleStamp.fill(0);
    if (this.initialImage.length <= this.mem.length) {
      this.mem.set(this.initialImage, 0);
    }
    this.pc = 0;
    this.cycles = 0;
    this.frames = 0;
    this.cyclesSinceVblank = 0;
    this.fault = null;
    this.lastWrittenAddr = null;
    this.syncInputRegisters();
    this.refreshRandomRegister();
    this.status = autoStart ? 'RUNNING' : 'PAUSED';
  }

  public resizeMemory(newSize: number, programWords?: ArrayLike<number>): void {
    const nextLayout = computeMemoryMap(newSize);
    const imageToKeep = programWords
      ? Int32Array.from(programWords, (w) => w | 0)
      : this.initialImage;

    if (imageToKeep.length > nextLayout.programCapacity) {
      throw new RangeError(
        `Active program (${imageToKeep.length.toLocaleString()} words) does not fit in ${nextLayout.programCapacity.toLocaleString()} words of Program RAM.`
      );
    }

    this.layout = nextLayout;
    this.mem = new Int32Array(newSize);
    this.writeCycleStamp = new Uint32Array(newSize);
    this.initialImage = imageToKeep;
    this.reset(false);
  }

  public poke(addr: number, value: number): void {
    if (addr < 0 || addr >= this.layout.memSize) {
      throw new RangeError(`Address ${addr} is outside valid memory [0..${this.layout.memSize - 1}].`);
    }
    this.mem[addr] = value | 0;
    this.lastWrittenAddr = addr;
    this.writeCycleStamp[addr] = Math.max(1, this.cycles >>> 0);
    this.syncInputRegisters();
  }

  private raiseFault(fault: CpuFault): 'FAULT' {
    this.fault = fault;
    this.status = 'FAULT';
    return 'FAULT';
  }

  /**
   * Executes a single SUBLEQ instruction:
   *   mem[B] = mem[B] - mem[A]
   *   if (mem[B] <= 0) PC = C else PC = PC + 3
   */
  public step(): StepOutcome {
    if (this.status === 'FAULT') return 'FAULT';
    if (this.status === 'HALTED') return 'HALTED';

    const { memSize, inRandomAddr, syncVblankAddr } = this.layout;
    const pc = this.pc;

    if (pc === -1) {
      this.status = 'HALTED';
      return 'HALTED';
    }

    if (pc < -1 || pc > memSize - 3) {
      const msg =
        pc < -1
          ? `Program Counter jumped to invalid negative address ${pc} (only -1 is a valid HALT address).`
          : `Program Counter at ${pc} (${formatHexAddr(pc, memSize)}) cannot fetch a 3-word SUBLEQ instruction within memory size ${memSize.toLocaleString()} (max valid PC is ${memSize - 3}).`;
      return this.raiseFault({
        code: 'PC_OUT_OF_BOUNDS',
        title: 'Instruction Fetch Out of Bounds',
        message: msg,
        pc,
        instruction: null,
        badAddress: pc,
        operandName: 'PC',
        cycle: this.cycles,
      });
    }

    const aAddr = this.mem[pc];
    const bAddr = this.mem[pc + 1];
    const cAddr = this.mem[pc + 2];
    const instr: [number, number, number] = [aAddr, bAddr, cAddr];

    const aOutOfBounds = aAddr < 0 || aAddr >= memSize;
    if (aOutOfBounds && !this.zeroOnOutOfBoundsRead) {
      return this.raiseFault({
        code: 'MEM_READ_OOB',
        title: 'Invalid Memory Read (Operand A)',
        message: `Instruction at PC=${pc} (${formatHexAddr(pc, memSize)}) tried to read mem[A] at out-of-bounds address A=${aAddr} (valid range: 0..${memSize - 1}).`,
        pc,
        instruction: instr,
        badAddress: aAddr,
        operandName: 'A',
        cycle: this.cycles,
      });
    }

    if (bAddr < 0 || bAddr >= memSize) {
      return this.raiseFault({
        code: 'MEM_WRITE_OOB',
        title: 'Invalid Memory Access (Operand B)',
        message: `Instruction at PC=${pc} (${formatHexAddr(pc, memSize)}) tried to read/write mem[B] at out-of-bounds address B=${bAddr} (valid range: 0..${memSize - 1}).`,
        pc,
        instruction: instr,
        badAddress: bAddr,
        operandName: 'B',
        cycle: this.cycles,
      });
    }

    if (this.strictReadOnlyMmio && isReadOnlyMmio(bAddr, this.layout)) {
      return this.raiseFault({
        code: 'MEM_WRITE_READONLY',
        title: 'Write to Read-Only Hardware Input Register',
        message: `Instruction at PC=${pc} (${formatHexAddr(pc, memSize)}) attempted to modify read-only MMIO input register at B=${bAddr} (${formatHexAddr(bAddr, memSize)}).`,
        pc,
        instruction: instr,
        badAddress: bAddr,
        operandName: 'B',
        cycle: this.cycles,
      });
    }

    // Refresh IN_RANDOM right before reading if A reads it
    if (aAddr === inRandomAddr) {
      this.refreshRandomRegister();
    }

    const valA = aOutOfBounds ? 0 : this.mem[aAddr];
    const valB = this.mem[bAddr];
    const result = (valB - valA) | 0;

    this.mem[bAddr] = result;
    this.cycles += 1;
    this.cyclesSinceVblank += 1;
    this.lastWrittenAddr = bAddr;
    this.writeCycleStamp[bAddr] = this.cycles >>> 0;

    // Keep read-only registers intact if strictReadOnlyMmio is disabled
    if (!this.strictReadOnlyMmio && isReadOnlyMmio(bAddr, this.layout)) {
      this.syncInputRegisters();
    }

    // Standard SUBLEQ branch condition
    const nextPc = result <= 0 ? cAddr : pc + 3;
    this.pc = nextPc;

    // Handle clean halt immediately when branching to -1
    if (nextPc === -1) {
      this.status = 'HALTED';
      return 'HALTED';
    }

    // Validate invalid negative jump target right away so the faulting instruction is clear
    if (nextPc < -1 || nextPc > memSize - 3) {
      const msg =
        nextPc < -1
          ? `Instruction at PC=${pc} branched to invalid negative address C=${nextPc} (use -1 to halt).`
          : `Instruction at PC=${pc} branched to out-of-bounds PC=${nextPc} (max valid PC is ${memSize - 3}).`;
      return this.raiseFault({
        code: 'PC_OUT_OF_BOUNDS',
        title: 'Invalid Branch Target (Operand C)',
        message: msg,
        pc,
        instruction: instr,
        badAddress: nextPc,
        operandName: 'C',
        cycle: this.cycles,
      });
    }

    // Check VBlank synchronization register write
    if (bAddr === syncVblankAddr && result !== 0) {
      this.mem[syncVblankAddr] = 0;
      this.cyclesSinceVblank = 0;
      this.frames += 1;
      this.tickSoundLengths();
      return 'VBLANK';
    }

    if (this.watchdogCycles > 0 && this.cyclesSinceVblank >= this.watchdogCycles) {
      return this.raiseFault({
        code: 'CYCLE_WATCHDOG',
        title: 'Watchdog Cycle Limit Exceeded',
        message: `Executed ${this.cyclesSinceVblank.toLocaleString()} consecutive instructions without VBlank sync or halt (limit: ${this.watchdogCycles.toLocaleString()}).`,
        pc: this.pc,
        instruction: [this.mem[this.pc], this.mem[this.pc + 1], this.mem[this.pc + 2]],
        cycle: this.cycles,
      });
    }

    return 'CONTINUE';
  }

  /**
   * Runs up to `maxSteps` instructions, stopping early on VBLANK, HALTED, or FAULT.
   */
  public runSlice(maxSteps: number): FrameRunResult {
    let executed = 0;
    let outcome: StepOutcome = 'CONTINUE';
    while (executed < maxSteps) {
      outcome = this.step();
      if (outcome === 'CONTINUE') {
        executed += 1;
      } else {
        if (outcome === 'VBLANK' || outcome === 'HALTED') {
          executed += 1;
        }
        break;
      }
    }
    return { executed, outcome };
  }
}
