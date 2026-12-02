import { validateMemSize } from '../core/memoryMap';
import { formatIconComment, normalizeIconCode } from '../core/romIcon';
import { romTitle } from '../core/romMeta';

export const ACCEPTED_IMPORT_EXTENSIONS = '.asm,.s,.subleq,.sq,.txt,.json';

export interface ImportedProgramData {
  name: string;
  description: string;
  source: string;
  preferredMemSize?: number;
}

export interface ExportBundleJson {
  format: 'subleq-program-v1';
  name: string;
  description: string;
  memSize: number;
  icon?: string;
  source: string;
  words: number[];
  exportedAt: string;
}

const NON_TEXT_CONTROLS = /[\x00-\x08\x0e-\x1f\x7f-\x9f]/;
const SVG_START = /^(?:\s|<\?xml[^?]*\?>|<!--(?:(?!-->)[\s\S])*-->|<!doctype\s+svg\b[^>]*>)*<svg[\s/>]/i;

function textImportError(filename: string): Error {
  return new Error(`Cannot import "${filename}". Choose a UTF-8 or UTF-16 text file.`);
}

export async function readImportedFile(file: File): Promise<ImportedProgramData> {
  if (/^(?:image\/|audio\/|video\/|font\/|application\/pdf$)/i.test(file.type)) {
    throw textImportError(file.name);
  }

  const bytes = new Uint8Array(await file.arrayBuffer());
  // Require a byte-order mark for UTF-16 so arbitrary bytes with NULs aren't interpreted as text.
  const encoding = bytes[0] === 0xff && bytes[1] === 0xfe ? 'utf-16le'
    : bytes[0] === 0xfe && bytes[1] === 0xff ? 'utf-16be'
    : 'utf-8';
  let text: string;
  try {
    text = new TextDecoder(encoding, { fatal: true }).decode(bytes);
  } catch {
    throw textImportError(file.name);
  }
  return parseImportedFile(file.name, text);
}

export function slugifyFilename(name: string): string {
  const slug = name
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
  return slug || 'subleq-program';
}

export function formatRawWords(words: ArrayLike<number>): string {
  const lines: string[] = [
    '; Raw SUBLEQ word image (3 words per line: A B C)',
  ];
  for (let i = 0; i < words.length; i += 3) {
    const chunk: number[] = [];
    for (let k = i; k < Math.min(i + 3, words.length); k++) {
      chunk.push(words[k]);
    }
    const text = chunk.map((n) => String(n).padStart(7, ' ')).join(' ').trimStart();
    // A short tail is data, not an instruction: a bare 2-word line would assemble as `A, B, next`
    lines.push(chunk.length === 3 ? text : `.word ${chunk.join(', ')}`);
  }
  return lines.join('\n') + '\n';
}

export function parseImportedFile(filename: string, content: string): ImportedProgramData {
  if (NON_TEXT_CONTROLS.test(content) || SVG_START.test(content) || content.startsWith('%PDF-')) {
    throw textImportError(filename);
  }
  const baseName = filename.replace(/\.[^.]+$/, '').trim() || 'Imported Program';
  const ext = (filename.split('.').pop() ?? '').toLowerCase();

  if (ext === 'json') {
    let parsed: unknown;
    try {
      parsed = JSON.parse(content);
    } catch (err) {
      throw new Error(
        `Invalid JSON file "${filename}": ${err instanceof Error ? err.message : String(err)}`
      );
    }

    if (Array.isArray(parsed)) {
      if (!parsed.every((n) => typeof n === 'number' && Number.isFinite(n))) {
        throw new Error(`JSON array in "${filename}" must contain only finite numbers.`);
      }
      return {
        name: baseName,
        description: `Imported raw word array (${parsed.length} words) from ${filename}`,
        source: formatRawWords(parsed.map((n) => n | 0)),
      };
    }

    if (parsed && typeof parsed === 'object') {
      const obj = parsed as Record<string, unknown>;
      const name = typeof obj.name === 'string' && obj.name.trim() ? obj.name.trim() : baseName;
      const description =
        typeof obj.description === 'string'
          ? obj.description
          : `Imported from ${filename}`;
      const rawMem = typeof obj.memSize === 'number' ? obj.memSize : obj.preferredMemSize;
      const preferredMemSize =
        typeof rawMem === 'number' && validateMemSize(rawMem).valid ? rawMem : undefined;

      if (typeof obj.source === 'string') {
        if (NON_TEXT_CONTROLS.test(obj.source)) throw textImportError(filename);
        return { name: romTitle(obj.source) || name, description, source: obj.source, preferredMemSize };
      }
      if (Array.isArray(obj.words) && obj.words.every((n) => typeof n === 'number')) {
        const raw = formatRawWords((obj.words as number[]).map((n) => n | 0));
        const icon = typeof obj.icon === 'string' ? normalizeIconCode(obj.icon) : null;
        return {
          name,
          description,
          source: icon ? `${formatIconComment(icon)}
${raw}` : raw,
          preferredMemSize,
        };
      }
    }

    throw new Error(
      `Unsupported JSON structure in "${filename}". Expected { source } or { words } or a numeric array.`
    );
  }

  // Plain-text assembly / SUBLEQ files (.asm, .s, .subleq, .sq, .txt, etc.)
  if (!content.trim()) {
    throw new Error(`File "${filename}" is empty.`);
  }

  return {
    name: romTitle(content) || baseName,
    description: `Imported from ${filename}`,
    source: content,
  };
}

export function triggerDownload(filename: string, content: string, mime = 'text/plain'): void {
  const blob = new Blob([content], { type: `${mime};charset=utf-8` });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);
  URL.revokeObjectURL(url);
}
