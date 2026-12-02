export const DISPLAY_WIDTH = 32;
export const DISPLAY_HEIGHT = 32;
export const VRAM_WORDS = DISPLAY_WIDTH * DISPLAY_HEIGHT; // 1024
export const MMIO_WORDS = 16;
export const RESERVED_TOP_WORDS = MMIO_WORDS + VRAM_WORDS; // 1040

export const MIN_MEM_SIZE = 2048;
export const MAX_MEM_SIZE = 4_194_304; // 4M words (16 MB)
export const DEFAULT_MEM_SIZE = 65_536; // 64K words (256 KB)

export const MEMORY_PRESETS = [
  { label: '16 KB', words: 4_096 },
  { label: '64 KB', words: 16_384 },
  { label: '256 KB', words: 65_536 },
  { label: '1 MB', words: 262_144 },
  { label: '4 MB', words: 1_048_576 },
  { label: '16 MB', words: 4_194_304 },
] as const;

/** Bytes per memory word (32-bit words). */
export const BYTES_PER_WORD = 4;

/** Human size of a number of words, in bytes: "512 B", "7.4 KB", "256 KB", "16 MB". */
export function formatBytes(words: number): string {
  const bytes = words * BYTES_PER_WORD;
  if (bytes < 1024) return `${bytes} B`;
  const [value, unit] = bytes < 1024 * 1024 ? [bytes / 1024, 'KB'] : [bytes / (1024 * 1024), 'MB'];
  return `${Number.isInteger(value) ? value : value.toFixed(1)} ${unit}`;
}

export interface MemoryMapLayout {
  memSize: number;
  programStart: number;
  programEnd: number;
  programCapacity: number;
  mmioBase: number;
  mmioEnd: number;
  inLeftAddr: number;
  inRightAddr: number;
  inActionAddr: number;
  inRandomAddr: number;
  syncVblankAddr: number;
  inUpAddr: number;
  inDownAddr: number;
  /** Sound chip: 3 square-wave channels x [NOTE, VOL, LEN] registers. */
  soundBase: number;
  vramBase: number;
  vramEnd: number;
}

export function validateMemSize(size: number): { valid: boolean; error?: string } {
  if (!Number.isFinite(size) || !Number.isInteger(size)) {
    return { valid: false, error: 'Memory size must be a whole number of 4-byte words.' };
  }
  if (size < MIN_MEM_SIZE) {
    return {
      valid: false,
      error: `Memory must be at least ${formatBytes(MIN_MEM_SIZE)} (the inputs, sound chip and 32×32 screen take ${formatBytes(1040)}).`,
    };
  }
  if (size > MAX_MEM_SIZE) {
    return {
      valid: false,
      error: `Memory cannot exceed ${formatBytes(MAX_MEM_SIZE)}.`,
    };
  }
  return { valid: true };
}

export function computeMemoryMap(memSize: number = DEFAULT_MEM_SIZE): MemoryMapLayout {
  const check = validateMemSize(memSize);
  if (!check.valid) {
    throw new RangeError(check.error);
  }
  const vramBase = memSize - VRAM_WORDS;
  const mmioBase = vramBase - MMIO_WORDS;
  return {
    memSize,
    programStart: 0,
    programEnd: mmioBase - 1,
    programCapacity: mmioBase,
    mmioBase,
    mmioEnd: vramBase - 1,
    inLeftAddr: mmioBase + 0,
    inRightAddr: mmioBase + 1,
    inActionAddr: mmioBase + 2,
    inRandomAddr: mmioBase + 3,
    syncVblankAddr: mmioBase + 4,
    inUpAddr: mmioBase + 5,
    inDownAddr: mmioBase + 6,
    soundBase: mmioBase + 7,
    vramBase,
    vramEnd: memSize - 1,
  };
}

/** Sound chip register layout: channel c (0..2) uses soundBase + 3*c + {0: NOTE, 1: VOL, 2: LEN}. */
export const SOUND_CHANNELS = 3;
export const SOUND_REGS_PER_CHANNEL = 3;

export function soundRegAddr(
  layout: MemoryMapLayout,
  channel: number,
  reg: 'NOTE' | 'VOL' | 'LEN'
): number {
  const offset = reg === 'NOTE' ? 0 : reg === 'VOL' ? 1 : 2;
  return layout.soundBase + channel * SOUND_REGS_PER_CHANNEL + offset;
}

/** Hardware input registers (IN_LEFT, IN_RIGHT, IN_ACTION, IN_RANDOM, IN_UP, IN_DOWN) are read-only. */
export function isReadOnlyMmio(addr: number, layout: MemoryMapLayout): boolean {
  return (
    (addr >= layout.inLeftAddr && addr <= layout.inRandomAddr) ||
    addr === layout.inUpAddr ||
    addr === layout.inDownAddr
  );
}

export function formatHexAddr(addr: number, memSize: number): string {
  if (addr < 0) return `${addr}`;
  const digits = memSize > 0x10000 ? 6 : 4;
  return '0x' + addr.toString(16).toUpperCase().padStart(digits, '0');
}
