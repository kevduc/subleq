import { describe, expect, it } from 'vitest';
import { formatRawWords, parseImportedFile, readImportedFile } from './importExport';
import { assemble } from '../core/assembler';

describe('Import / Export (.asm, .subleq, .json)', () => {
  it('reads Unicode text even when it contains invalid assembly', async () => {
    const source = '; café 🐝\r\ninvalid_opcode, 0, -1';
    const utf8 = new File([source], 'unfinished.asm');
    const utf16Text = `\uFEFF${source}`;
    const utf16Bytes = new Uint8Array(utf16Text.length * 2);
    const view = new DataView(utf16Bytes.buffer);
    for (let index = 0; index < utf16Text.length; index++) {
      view.setUint16(index * 2, utf16Text.charCodeAt(index), true);
    }
    const utf16 = new File([utf16Bytes], 'unfinished.txt');
    for (const file of [utf8, utf16]) {
      const imported = await readImportedFile(file);
      expect(imported.source).toBe(source);
      expect(assemble(imported.source, 4096).ok).toBe(false);
    }
  });

  it('rejects renamed images, binary control bytes and media files', async () => {
    const files = [
      new File([Uint8Array.of(0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a)], 'renamed.asm'),
      new File([Uint8Array.of(0x50, 0x4b, 0x03, 0x04, 0)], 'archive.txt'),
      new File(['<?xml version="1.0"?>\n<svg xmlns="http://www.w3.org/2000/svg"/>'], 'renamed.asm'),
      new File(['ASCII image data'], 'graphic.xpm', { type: 'image/x-xpixmap' }),
    ];
    for (const file of files) {
      await expect(readImportedFile(file)).rejects.toThrow('Choose a UTF-8 or UTF-16 text file');
    }
    expect(() => parseImportedFile('bundle.json', JSON.stringify({ source: '0\0, 0, -1' })))
      .toThrow('Choose a UTF-8 or UTF-16 text file');
  });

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

  it('prefers the source title over the filename and JSON bundle name', () => {
    const source = '// @Title:  A new ROM  \r\n0 0 -1';
    expect(parseImportedFile('old-name.subleq', source).name).toBe('A new ROM');
    expect(parseImportedFile('old-name.json', JSON.stringify({ name: 'Old Name', source })).name)
      .toBe('A new ROM');
  });

  it('imports raw JSON numeric arrays and formats them into 3-word SUBLEQ lines', () => {
    const imported = parseImportedFile('raw.json', '[3, 3, -1, 42]');
    expect(imported.source).toContain('3');
    expect(imported.source).toContain('-1');
    expect(imported.source).toContain('42');
  });

  it('raw .subleq exports re-assemble to the exact same words for any length', () => {
    for (const words of [[1], [1, 2], [1, 2, 3], [1, 2, 3, 4], [1, 2, 3, 4, 5], [5, -6, 7, 8, 9, 10]]) {
      const res = assemble(formatRawWords(words), 4096);
      expect(res.ok).toBe(true);
      expect(Array.from(res.words)).toEqual(words);
    }
  });
});
