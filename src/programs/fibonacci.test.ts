import { describe, expect, it } from 'vitest';
import { assemble } from '../core/assembler';
import { SubleqCPU } from '../core/cpu';
import { BUILTIN_PROGRAMS } from './presets';

describe('Fibonacci ROM', () => {
  it('runs and halts cleanly on Action', () => {
    const fib = BUILTIN_PROGRAMS.find((p) => p.id === 'preset:fibonacci')!;
    const fibAsm = assemble(fib.source, 4096);
    const cpu = new SubleqCPU({ memSize: 4096 });
    cpu.loadProgram(fibAsm.words, true);
    expect(cpu.runSlice(100_000).outcome).toBe('VBLANK');
    cpu.setInputs({ action: true });
    expect(cpu.runSlice(100_000).outcome).toBe('HALTED');
    expect(cpu.status).toBe('HALTED');
  });
});
