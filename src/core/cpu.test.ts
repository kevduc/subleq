import { describe, expect, it } from 'vitest';
import { SubleqCPU } from './cpu';
import { assemble } from './assembler';
import { DEFAULT_MEM_SIZE } from './memoryMap';

describe('SubleqCPU', () => {
  it('initializes with default 64K memory and top-anchored MMIO/VRAM', () => {
    const cpu = new SubleqCPU();
    expect(cpu.mem.length).toBe(DEFAULT_MEM_SIZE);
    expect(cpu.layout.vramBase).toBe(65536 - 1024);
    expect(cpu.layout.mmioBase).toBe(65536 - 1040);
    expect(cpu.layout.programCapacity).toBe(65536 - 1040);
  });

  it('executes subtraction, fallthrough, conditional branch, and clean halt (-1)', () => {
    const cpu = new SubleqCPU({ memSize: 4096 });
    // Program:
    // 0: subleq [9]=3 from [10]=10 -> [10]=7 (>0, fallthrough to 3)
    // 3: subleq [10]=7 from [10]=7 -> [10]=0 (<=0, jump to 6)
    // 6: subleq [10]=0 from [10]=0 -> [10]=0 (<=0, jump to -1 HALT)
    // 9: data 3, 10
    cpu.loadProgram([9, 10, 99, 10, 10, 6, 10, 10, -1, 3, 10], true);

    expect(cpu.step()).toBe('CONTINUE');
    expect(cpu.mem[10]).toBe(7);
    expect(cpu.pc).toBe(3);

    expect(cpu.step()).toBe('CONTINUE');
    expect(cpu.mem[10]).toBe(0);
    expect(cpu.pc).toBe(6);

    expect(cpu.step()).toBe('HALTED');
    expect(cpu.pc).toBe(-1);
    expect(cpu.status).toBe('HALTED');
  });

  it('faults with MEM_READ_OOB when operand A is out of bounds', () => {
    const cpu = new SubleqCPU({ memSize: 4096 });
    cpu.loadProgram([9999, 0, 0], true);
    expect(cpu.step()).toBe('FAULT');
    expect(cpu.status).toBe('FAULT');
    expect(cpu.fault?.code).toBe('MEM_READ_OOB');
    expect(cpu.fault?.badAddress).toBe(9999);
    expect(cpu.fault?.operandName).toBe('A');
  });

  it('can substitute zero for an invalid A without changing write or jump checks', () => {
    const cpu = new SubleqCPU({ memSize: 4096, zeroOnOutOfBoundsRead: true });
    cpu.loadProgram([-1, 6, -1, 4096, 7, -1, 17, 0], true);
    expect(cpu.step()).toBe('CONTINUE');
    expect(cpu.pc).toBe(3);
    expect(cpu.mem[6]).toBe(17);
    expect(cpu.step()).toBe('HALTED');

    cpu.loadProgram([4096, 4096, 0], true);
    expect(cpu.step()).toBe('FAULT');
    expect(cpu.fault?.code).toBe('MEM_WRITE_OOB');

    cpu.loadProgram([4096, 3, 4096, 0], true);
    expect(cpu.step()).toBe('FAULT');
    expect(cpu.fault?.code).toBe('PC_OUT_OF_BOUNDS');
  });

  it('faults with MEM_WRITE_OOB when operand B is negative or past memory end', () => {
    const cpu = new SubleqCPU({ memSize: 4096 });
    cpu.loadProgram([0, -5, 0], true);
    expect(cpu.step()).toBe('FAULT');
    expect(cpu.fault?.code).toBe('MEM_WRITE_OOB');
    expect(cpu.fault?.badAddress).toBe(-5);
  });

  it('faults with PC_OUT_OF_BOUNDS when jumping to invalid negative PC != -1 or >= memSize - 2', () => {
    const cpu = new SubleqCPU({ memSize: 4096 });
    cpu.loadProgram([3, 3, -2, 5], true);
    expect(cpu.step()).toBe('FAULT');
    expect(cpu.fault?.code).toBe('PC_OUT_OF_BOUNDS');
    expect(cpu.fault?.badAddress).toBe(-2);
    expect(cpu.fault?.operandName).toBe('C');
  });

  it('faults with MEM_WRITE_READONLY when writing to hardware input registers', () => {
    const cpu = new SubleqCPU({ memSize: 4096 });
    cpu.loadProgram([0, cpu.layout.inLeftAddr, 0], true);
    expect(cpu.step()).toBe('FAULT');
    expect(cpu.fault?.code).toBe('MEM_WRITE_READONLY');
    expect(cpu.fault?.badAddress).toBe(cpu.layout.inLeftAddr);
  });

  it('yields VBLANK and auto-clears SYNC_VBLANK when written non-zero', () => {
    const cpu = new SubleqCPU({ memSize: 4096 });
    // mem[3] = 1; subleq 3, SYNC_VBLANK, 0 -> mem[SYNC_VBLANK] becomes -1 (<=0), jumps to 0 and yields VBLANK
    cpu.loadProgram([3, cpu.layout.syncVblankAddr, 0, 1], true);
    const res = cpu.runSlice(100);
    expect(res.outcome).toBe('VBLANK');
    expect(res.executed).toBe(1);
    expect(cpu.pc).toBe(0);
    expect(cpu.mem[cpu.layout.syncVblankAddr]).toBe(0);
    expect(cpu.frames).toBe(1);
  });

  it('resizes memory dynamically and updates MMIO/VRAM layout', () => {
    const cpu = new SubleqCPU({ memSize: 4096 });
    cpu.loadProgram([3, 3, -1, 42]);
    cpu.resizeMemory(131072);
    expect(cpu.mem.length).toBe(131072);
    expect(cpu.layout.vramBase).toBe(131072 - 1024);
    expect(cpu.mem[3]).toBe(42);
  });
});

describe('D-pad inputs and sound chip registers', () => {
  it('exposes IN_UP / IN_DOWN as read-only input registers', () => {
    const cpu = new SubleqCPU({ memSize: 4096 });
    const { inUpAddr, inDownAddr } = cpu.layout;
    cpu.setInputs({ up: true });
    expect(cpu.mem[inUpAddr]).toBe(1);
    expect(cpu.mem[inDownAddr]).toBe(0);
    cpu.setInputs({ up: false, down: true });
    expect(cpu.mem[inUpAddr]).toBe(0);
    expect(cpu.mem[inDownAddr]).toBe(1);
    // Writing to IN_UP faults like the other input registers
    cpu.loadProgram([3, inUpAddr, 0, 1], true);
    cpu.step();
    expect(cpu.fault?.code).toBe('MEM_WRITE_READONLY');
  });

  it('counts SNDn_LEN down once per frame and silences the channel when it expires', () => {
    const src = `
      start:
        SND1_NOTE, SND1_NOTE
        neg_note, SND1_NOTE
        SND1_VOL, SND1_VOL
        neg_vol, SND1_VOL
        SND1_LEN, SND1_LEN
        neg_len, SND1_LEN
      loop:
        one, SYNC_VBLANK, loop
      one: .word 1
      neg_note: .word -49
      neg_vol: .word -12
      neg_len: .word -3
    `;
    const asm = assemble(src, 4096);
    expect(asm.ok).toBe(true);
    const cpu = new SubleqCPU({ memSize: 4096 });
    cpu.loadProgram(asm.words, true);
    const note = asm.symbols.get('SND1_NOTE')!;
    const vol = asm.symbols.get('SND1_VOL')!;
    const len = asm.symbols.get('SND1_LEN')!;
    cpu.runSlice(1000); // setup + first frame
    expect([cpu.mem[note], cpu.mem[vol], cpu.mem[len]]).toEqual([49, 12, 2]);
    cpu.runSlice(1000);
    expect([cpu.mem[vol], cpu.mem[len]]).toEqual([12, 1]);
    cpu.runSlice(1000);
    expect([cpu.mem[note], cpu.mem[vol], cpu.mem[len]]).toEqual([49, 0, 0]);
  });
});
