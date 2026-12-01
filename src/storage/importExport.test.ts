import { describe, expect, it } from 'vitest';
import { parseImportedFile } from './importExport';

describe('Import / Export (.asm, .subleq, .json)', () => {
  it('imports .asm assembly files directly and derives title from filename', () => {
    const asmContent = `; My custom SUBLEQ asm\nstart: subleq a, a, HALT\na: 0\n`;
    const imported = parseImportedFile('pong_clone.asm', asmContent);
    expect(imported.name).toBe('pong_clone');
    expect(imported.source).toBe(asmContent);
  });

  it('imports .json program bundles including custom memSize', () => {
    const bundle = JSON.stringify({
      format: 'subleq-program-v1',
      name: 'Big RAM Demo',
      description: 'Uses 256K words',
      memSize: 262144,
      source: 'subleq 0, 0, -1',
      words: [0, 0, -1],
    });
    const imported = parseImportedFile('demo.json', bundle);
    expect(imported.name).toBe('Big RAM Demo');
    expect(imported.preferredMemSize).toBe(262144);
    expect(imported.source).toBe('subleq 0, 0, -1');
  });

  it('imports raw JSON numeric arrays and formats them into 3-word SUBLEQ lines', () => {
    const imported = parseImportedFile('raw.json', '[3, 3, -1, 42]');
    expect(imported.source).toContain('3');
    expect(imported.source).toContain('-1');
    expect(imported.source).toContain('42');
  });
});
