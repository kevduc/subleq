export const DISPLAY_WIDTH = 32;
export const DISPLAY_HEIGHT = 32;
export const VRAM_WORDS = DISPLAY_WIDTH * DISPLAY_HEIGHT; // 1024
export const MMIO_WORDS = 16;
export const RESERVED_TOP_WORDS = MMIO_WORDS + VRAM_WORDS; // 1040

export const MIN_MEM_SIZE = 2048;
export const MAX_MEM_SIZE = 4_194_304; // 4M words (16 MB)
export const DEFAULT_MEM_SIZE = 65_536; // 64K words (256 KB)

export const MEMORY_PRESETS = [
  { label: '4K', words: 4_096 },
  { label: '16K', words: 16_384 },
  { label: '64K', words: 65_536 },
  { label: '256K', words: 262_144 },
  { label: '1M', words: 1_048_576 },
  { label: '4M', words: 4_194_304 },
] as const;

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
    return { valid: false, error: 'Memory size must be a whole integer number of words.' };
  }
  if (size < MIN_MEM_SIZE) {
    return {
      valid: false,
      error: `Memory size must be at least ${MIN_MEM_SIZE.toLocaleString()} words (1,040 words are reserved for MMIO + 32×32 VRAM).`,
    };
  }
  if (size > MAX_MEM_SIZE) {
    return {
      valid: false,
      error: `Memory size cannot exceed ${MAX_MEM_SIZE.toLocaleString()} words (16 MB).`,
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
