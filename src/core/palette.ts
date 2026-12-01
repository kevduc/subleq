export interface PaletteEntry {
  index: number;
  name: string;
  hex: string;
  rgb: [number, number, number];
}

// 16-color classic retro microcomputer palette (PICO-8 / home computer inspired)
export const RETRO_PALETTE: readonly PaletteEntry[] = [
  { index: 0, name: 'Void Black', hex: '#0d0e15', rgb: [13, 14, 21] },
  { index: 1, name: 'Deep Navy', hex: '#1d2b53', rgb: [29, 43, 83] },
  { index: 2, name: 'Royal Plum', hex: '#7e2553', rgb: [126, 37, 83] },
  { index: 3, name: 'Retro Emerald', hex: '#008751', rgb: [0, 135, 81] },
  { index: 4, name: 'Warm Umber', hex: '#ab5236', rgb: [171, 82, 54] },
  { index: 5, name: 'Slate Charcoal', hex: '#5f574f', rgb: [95, 87, 79] },
  { index: 6, name: 'Silver Mist', hex: '#c2c3c7', rgb: [194, 195, 199] },
  { index: 7, name: 'Phosphor White', hex: '#fff1e8', rgb: [255, 241, 232] },
  { index: 8, name: 'Crimson', hex: '#ff004d', rgb: [255, 0, 77] },
  { index: 9, name: 'Amber Orange', hex: '#ffa300', rgb: [255, 163, 0] },
  { index: 10, name: 'Solar Yellow', hex: '#ffec27', rgb: [255, 236, 39] },
  { index: 11, name: 'Neon Lime', hex: '#00e436', rgb: [0, 228, 54] },
  { index: 12, name: 'Sky Cyan', hex: '#29adff', rgb: [41, 173, 255] },
  { index: 13, name: 'Dusk Indigo', hex: '#83769c', rgb: [131, 118, 156] },
  { index: 14, name: 'Hot Magenta', hex: '#ff77a8', rgb: [255, 119, 168] },
  { index: 15, name: 'Soft Peach', hex: '#ffccaa', rgb: [255, 204, 170] },
] as const;
