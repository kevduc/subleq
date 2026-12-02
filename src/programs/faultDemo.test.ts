import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS } from './presets';

describe('Fault Tester ROM', () => {
  it('triggers all 3 fault types on demand', () => {
    const faultDemo = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:fault-demo')!;
    const faultAsm = assemble(faultDemo.source, 4096);
    const cpu = new SubleqCPU({ memSize: 4096 });

    // 1. Action -> MEM_READ_OOB
    cpu.setInputs({ action: true, left: false, right: false });
    cpu.loadProgram(faultAsm.words, true);
    expect(cpu.runSlice(10_000).outcome).toBe('FAULT');
    expect(cpu.fault?.code).toBe('MEM_READ_OOB');

    // 2. Left -> MEM_WRITE_READONLY
    cpu.setInputs({ action: false, left: true, right: false });
    cpu.loadProgram(faultAsm.words, true);
    expect(cpu.runSlice(10_000).outcome).toBe('FAULT');
    expect(cpu.fault?.code).toBe('MEM_WRITE_READONLY');

    // 3. Right -> PC_OUT_OF_BOUNDS
    cpu.setInputs({ action: false, left: false, right: true });
    cpu.loadProgram(faultAsm.words, true);
    expect(cpu.runSlice(10_000).outcome).toBe('FAULT');
    expect(cpu.fault?.code).toBe('PC_OUT_OF_BOUNDS');
  });
});
