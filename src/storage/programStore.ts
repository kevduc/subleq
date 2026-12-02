import { DEFAULT_GEMINI_MODEL } from '../ai/gemini';
import { DEFAULT_MEM_SIZE, validateMemSize } from '../core/memoryMap';
import { ProgramEntry } from '../programs/presets';

const DB_NAME = 'subleq_emulator_db';
const DB_VERSION = 1;
const STORE_PROGRAMS = 'user_programs';
const LS_FALLBACK_PROGRAMS = 'subleq:user_programs_v1';
const LS_SETTINGS = 'subleq:settings_v1';
const LS_WORKSPACE = 'subleq:workspace_session_v1';

export type ClockSpeedId = '1hz' | '10hz' | '250hz' | '5khz' | 'vblank60' | 'turbo';

export interface ActiveWorkspaceSession {
  programId: string;
  programBuiltIn: boolean;
  programDescription: string;
  title: string;
  programSource?: string;
  editorSource: string;
  loadedSource: string;
  isRunning: boolean;
}

export function loadWorkspaceSession(): ActiveWorkspaceSession | null {
  try {
    const raw = localStorage.getItem(LS_WORKSPACE);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Partial<ActiveWorkspaceSession>;
    if (
      typeof parsed.programId !== 'string' ||
      typeof parsed.title !== 'string' ||
      typeof parsed.editorSource !== 'string' ||
      typeof parsed.loadedSource !== 'string'
    ) {
      return null;
    }
    return {
      programId: parsed.programId,
      programBuiltIn: typeof parsed.programBuiltIn === 'boolean' ? parsed.programBuiltIn : true,
      programDescription:
        typeof parsed.programDescription === 'string' ? parsed.programDescription : '',
      title: parsed.title,
      programSource: typeof parsed.programSource === 'string' ? parsed.programSource : undefined,
      editorSource: parsed.editorSource,
      loadedSource: parsed.loadedSource,
      isRunning: typeof parsed.isRunning === 'boolean' ? parsed.isRunning : true,
    };
  } catch {
    return null;
  }
}

export function saveWorkspaceSession(session: ActiveWorkspaceSession): void {
  try {
    localStorage.setItem(LS_WORKSPACE, JSON.stringify(session));
  } catch {
    // Ignore storage quota / private mode errors
  }
}

export interface EmulatorSettings {
  memSize: number;
  strictReadOnlyMmio: boolean;
  zeroOnOutOfBoundsRead: boolean;
  watchdogCycles: number;
  clockSpeed: ClockSpeedId;
  showPixelGrid: boolean;
  soundMuted: boolean;
  keepRunningInBackground: boolean;
  /** Gemini API key for Ask AI (stays in this browser) */
  aiApiKey: string;
  aiModel: string;
}

export const DEFAULT_SETTINGS: EmulatorSettings = {
  memSize: DEFAULT_MEM_SIZE,
  strictReadOnlyMmio: true,
  zeroOnOutOfBoundsRead: false,
  watchdogCycles: 0,
  clockSpeed: 'vblank60',
  showPixelGrid: true,
  soundMuted: false,
  keepRunningInBackground: false,
  aiApiKey: '',
  aiModel: DEFAULT_GEMINI_MODEL,
};

export function loadSettings(): EmulatorSettings {
  try {
    const raw = localStorage.getItem(LS_SETTINGS);
    if (!raw) return { ...DEFAULT_SETTINGS };
    const parsed = JSON.parse(raw) as Partial<EmulatorSettings>;
    const memSize =
      typeof parsed.memSize === 'number' && validateMemSize(parsed.memSize).valid
        ? parsed.memSize
        : DEFAULT_MEM_SIZE;
    return {
      memSize,
      strictReadOnlyMmio:
        typeof parsed.strictReadOnlyMmio === 'boolean'
          ? parsed.strictReadOnlyMmio
          : DEFAULT_SETTINGS.strictReadOnlyMmio,
      zeroOnOutOfBoundsRead: parsed.zeroOnOutOfBoundsRead === true,
      watchdogCycles:
        typeof parsed.watchdogCycles === 'number' && parsed.watchdogCycles >= 0
          ? Math.floor(parsed.watchdogCycles)
          : 0,
      clockSpeed: parsed.clockSpeed ?? DEFAULT_SETTINGS.clockSpeed,
      showPixelGrid:
        typeof parsed.showPixelGrid === 'boolean'
          ? parsed.showPixelGrid
          : DEFAULT_SETTINGS.showPixelGrid,
      soundMuted:
        typeof parsed.soundMuted === 'boolean' ? parsed.soundMuted : DEFAULT_SETTINGS.soundMuted,
      keepRunningInBackground: parsed.keepRunningInBackground === true,
      aiApiKey: typeof parsed.aiApiKey === 'string' ? parsed.aiApiKey : '',
      aiModel:
        typeof parsed.aiModel === 'string' && parsed.aiModel.trim() ? parsed.aiModel : DEFAULT_GEMINI_MODEL,
    };
  } catch {
    return { ...DEFAULT_SETTINGS };
  }
}

export function saveSettings(settings: EmulatorSettings): void {
  try {
    localStorage.setItem(LS_SETTINGS, JSON.stringify(settings));
  } catch {
    // Ignore storage quota / private mode errors
  }
}

function openDatabase(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    if (typeof indexedDB === 'undefined') {
      reject(new Error('IndexedDB unavailable'));
      return;
    }
    const req = indexedDB.open(DB_NAME, DB_VERSION);
    req.onupgradeneeded = () => {
      const db = req.result;
      if (!db.objectStoreNames.contains(STORE_PROGRAMS)) {
        db.createObjectStore(STORE_PROGRAMS, { keyPath: 'id' });
      }
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error ?? new Error('Failed to open IndexedDB'));
  });
}

function readFallbackPrograms(): ProgramEntry[] {
  try {
    const raw = localStorage.getItem(LS_FALLBACK_PROGRAMS);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

function writeFallbackPrograms(programs: ProgramEntry[]): void {
  try {
    localStorage.setItem(LS_FALLBACK_PROGRAMS, JSON.stringify(programs));
  } catch {
    // Ignore fallback errors
  }
}

export async function listSavedPrograms(): Promise<ProgramEntry[]> {
  try {
    const db = await openDatabase();
    return await new Promise<ProgramEntry[]>((resolve, reject) => {
      const tx = db.transaction(STORE_PROGRAMS, 'readonly');
      const store = tx.objectStore(STORE_PROGRAMS);
      const req = store.getAll();
      req.onsuccess = () => {
        const items = (req.result as ProgramEntry[]) ?? [];
        items.sort((a, b) => b.updatedAt - a.updatedAt);
        resolve(items);
      };
      req.onerror = () => reject(req.error);
    });
  } catch {
    const fallback = readFallbackPrograms();
    fallback.sort((a, b) => b.updatedAt - a.updatedAt);
    return fallback;
  }
}

export async function saveUserProgram(program: ProgramEntry): Promise<ProgramEntry> {
  const entry: ProgramEntry = {
    ...program,
    builtIn: false,
    updatedAt: Date.now(),
  };
  try {
    const db = await openDatabase();
    await new Promise<void>((resolve, reject) => {
      const tx = db.transaction(STORE_PROGRAMS, 'readwrite');
      const store = tx.objectStore(STORE_PROGRAMS);
      store.put(entry);
      tx.oncomplete = () => resolve();
      tx.onerror = () => reject(tx.error);
    });
  } catch {
    const existing = readFallbackPrograms().filter((p) => p.id !== entry.id);
    existing.push(entry);
    writeFallbackPrograms(existing);
  }
  return entry;
}

export async function deleteUserProgram(id: string): Promise<void> {
  try {
    const db = await openDatabase();
    await new Promise<void>((resolve, reject) => {
      const tx = db.transaction(STORE_PROGRAMS, 'readwrite');
      const store = tx.objectStore(STORE_PROGRAMS);
      store.delete(id);
      tx.oncomplete = () => resolve();
      tx.onerror = () => reject(tx.error);
    });
  } catch {
    const next = readFallbackPrograms().filter((p) => p.id !== id);
    writeFallbackPrograms(next);
  }
}
