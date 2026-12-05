import React, { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react';
import {
  Play,
  Pause,
  SkipForward,
  RotateCcw,
  FolderOpen,
  Save,
  Upload,
  Download,
  Settings,
  Copy,
  Cpu,
} from 'lucide-react';
import { AssembleResult, assemble } from './core/assembler';
import { InputState, SubleqCPU } from './core/cpu';
import { formatBytes, formatHexAddr } from './core/memoryMap';
import {
  BUILTIN_PROGRAMS,
  DEFAULT_PROGRAM_ID,
  ProgramEntry,
  memSizeForProgram,
} from './programs/presets';
import {
  ACCEPTED_IMPORT_EXTENSIONS,
  ExportBundleJson,
  ImportedProgramData,
  formatRawWords,
  readImportedFile,
  slugifyFilename,
  triggerDownload,
} from './storage/importExport';
import {
  EmulatorSettings,
  deleteUserProgram,
  listSavedPrograms,
  loadSettings,
  loadWorkspaceSession,
  saveSettings,
  saveUserProgram,
  saveWorkspaceSession,
} from './storage/programStore';
import { AdvancedSettingsModal } from './components/AdvancedSettingsModal';
import { CodeEditorPanel } from './components/CodeEditorPanel';
import { FaultBanner } from './components/FaultBanner';
import { MemoryInspector } from './components/MemoryInspector';
import { ProgramLibraryModal } from './components/ProgramLibraryModal';
import { AiAssistPanel } from './components/AiAssistPanel';
import { IconEditor } from './components/IconEditor';
import { RetroDisplay } from './components/RetroDisplay';
import { RomIconBadge } from './components/RomIconBadge';
import { SoundOutput, readSoundChannels } from './core/soundOutput';
import {
  ensureSourceHasRomTitle,
  formatTitleComment,
  romDescription,
  romTitle,
  romTitleText,
  setSourceRomTitle,
} from './core/romMeta';
import {
  ensureSourceHasRomIcon,
  formatIconComment,
  findRomIconLine,
  resolveRomIcon,
  setSourceRomIcon,
} from './core/romIcon';

function isTypingElement(el: EventTarget | Element | null): boolean {
  if (!(el instanceof HTMLElement)) return false;
  const tag = el.tagName.toLowerCase();
  return tag === 'input' || tag === 'textarea' || tag === 'select' || el.isContentEditable;
}

/**
 * Keys typed into a field belong to that field. Check the event's own target too: pressing Enter
 * in a memory cell commits and removes the input before the event bubbles up here, so focus has
 * already moved to <body> by then.
 */
function isTypingKey(e: KeyboardEvent): boolean {
  return e.defaultPrevented || isTypingElement(e.target) || isTypingElement(document.activeElement);
}

export const App: React.FC = () => {
  const initialSettings = useMemo(() => loadSettings(), []);
  const defaultProgram = useMemo(
    () => BUILTIN_PROGRAMS.find((p) => p.id === DEFAULT_PROGRAM_ID) ?? BUILTIN_PROGRAMS[0],
    []
  );
  const restoredSession = useMemo(() => {
    const session = loadWorkspaceSession();
    const builtin = BUILTIN_PROGRAMS.find((prog) => prog.id === session?.programId);
    // Upgrade an open built-in if its loaded source only predates the title directive.
    if (!session || !builtin || romTitleText(session.loadedSource) !== null ||
        setSourceRomTitle(session.loadedSource, builtin.name) !== builtin.source) return session;
    return {
      ...session,
      loadedSource: builtin.source,
      editorSource: romTitleText(session.editorSource) === null
        ? setSourceRomTitle(session.editorSource, session.title || builtin.name)
        : session.editorSource,
    };
  }, []);

  const initialProgramEntry = useMemo<ProgramEntry>(() => {
    if (!restoredSession) return defaultProgram;
    const builtinMatch = BUILTIN_PROGRAMS.find((p) => p.id === restoredSession.programId);
    if (builtinMatch) return builtinMatch;
    return {
      id: restoredSession.programId,
      name: restoredSession.title,
      description: restoredSession.programDescription,
      source: restoredSession.programSource ?? restoredSession.loadedSource,
      builtIn: restoredSession.programBuiltIn,
      autoRun: restoredSession.isRunning,
      updatedAt: Date.now(),
    };
  }, [defaultProgram, restoredSession]);

  const [settings, setSettings] = useState<EmulatorSettings>(initialSettings);
  const [activeProgram, setActiveProgram] = useState<ProgramEntry>(initialProgramEntry);
  const [editorSource, setEditorSource] = useState<string>(
    restoredSession ? restoredSession.editorSource : defaultProgram.source
  );
  const [loadedSource, setLoadedSource] = useState<string>(
    restoredSession ? restoredSession.loadedSource : defaultProgram.source
  );
  const programTitle = useMemo(() => romTitleText(editorSource) ?? activeProgram.name, [editorSource, activeProgram.name]);
  const [savedPrograms, setSavedPrograms] = useState<ProgramEntry[]>([]);
  // A custom program counts as saved only while it exists in IndexedDB (deleting it makes it unsaved)
  const isActiveSaved =
    !activeProgram.builtIn && savedPrograms.some((p) => p.id === activeProgram.id);
  const activeIcon = useMemo(
    () =>
      resolveRomIcon(
        editorSource,
        activeProgram.id,
        BUILTIN_PROGRAMS.find((p) => p.id === activeProgram.id)?.source
      ),
    [editorSource, activeProgram.id]
  );

  // Initialize CPU & assemble active program synchronously so first paint is ready
  const initialBoot = useMemo(() => {
    const bootSource = restoredSession ? restoredSession.loadedSource : defaultProgram.source;
    const bootRunning = restoredSession ? restoredSession.isRunning : true;
    const cpu = new SubleqCPU({
      memSize: initialSettings.memSize,
      strictReadOnlyMmio: initialSettings.strictReadOnlyMmio,
      zeroOnOutOfBoundsRead: initialSettings.zeroOnOutOfBoundsRead,
      watchdogCycles: initialSettings.watchdogCycles,
    });
    const asm = assemble(bootSource, initialSettings.memSize);
    if (asm.ok) {
      cpu.loadProgram(asm.words, bootRunning);
      if (bootRunning) {
        cpu.runSlice(150_000);
      }
    }
    return { cpu, asm };
  }, [defaultProgram.source, initialSettings, restoredSession]);

  const cpuRef = useRef<SubleqCPU>(initialBoot.cpu);
  const autoplayStateAddress = useRef(
    initialBoot.asm.ok ? initialBoot.asm.symbols.get('AUTOPLAY_STATE') : undefined
  );
  const [asmResult, setAsmResult] = useState<AssembleResult>(initialBoot.asm);
  const loadedAddressToLine = useRef(initialBoot.asm.addressToLine);
  const diagnosticSource = useRef(loadedSource);
  const [renderTick, setRenderTick] = useState(1);
  const [backgroundPaused, setBackgroundPaused] = useState(
    () => !initialSettings.keepRunningInBackground && (document.hidden || !document.hasFocus())
  );

  const [isLibraryOpen, setIsLibraryOpen] = useState(false);
  const [settingsView, setSettingsView] = useState<'general' | 'ask-ai' | null>(null);
  const [isAiOpen, setIsAiOpen] = useState(false);
  const [aiErrorDraft, setAiErrorDraft] = useState<{ text: string } | null>(null);
  const [aiRomRevision, setAiRomRevision] = useState(0);
  const [isIconEditorOpen, setIsIconEditorOpen] = useState(false);
  const [exportMenuOpen, setExportMenuOpen] = useState(false);
  const [saveMenuOpen, setSaveMenuOpen] = useState(false);
  const [toast, setToast] = useState<{ text: string; kind: 'ok' | 'err' } | null>(null);
  const [focusLineReq, setFocusLineReq] = useState<{ line: number; nonce: number } | null>(null);
  const [jumpMemReq, setJumpMemReq] = useState<{ addr: number; nonce: number } | null>(null);
  const [isDragOver, setIsDragOver] = useState(false);

  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const exportMenuRef = useRef<HTMLDivElement | null>(null);
  const soundRef = useRef<SoundOutput>(new SoundOutput());
  const resetRef = useRef<() => void>(() => {});

  useLayoutEffect(() => {
    if (!exportMenuOpen) return;
    const menu = exportMenuRef.current;
    const anchor = menu?.parentElement;
    if (!menu || !anchor) return;

    const fitMenu = () => {
      const gutter = 8;
      const rightEdge = document.documentElement.clientWidth - gutter;
      const anchorRight = anchor.getBoundingClientRect().right;
      const menuWidth = menu.getBoundingClientRect().width;
      const menuRight = Math.max(gutter + menuWidth, Math.min(anchorRight, rightEdge));
      menu.style.right = `${anchorRight - menuRight}px`;
    };
    fitMenu();
    window.addEventListener('resize', fitMenu);
    return () => window.removeEventListener('resize', fitMenu);
  }, [exportMenuOpen]);

  // ROMs that expose AUTOPLAY_STATE let the host request takeover even for
  // keyboard keys that have no corresponding arcade input register.
  const requestAutoplayTakeover = () => {
    const address = autoplayStateAddress.current;
    if (address === undefined) return false;
    const { mem } = cpuRef.current;
    if (mem[address] !== 1 && mem[address] !== 2) return false;
    mem[address] = 2;
    return true;
  };

  // Browsers only start audio after a user gesture
  useEffect(() => {
    const unlock = () => soundRef.current.unlock();
    window.addEventListener('pointerdown', unlock);
    return () => window.removeEventListener('pointerdown', unlock);
  }, []);

  useEffect(() => {
    soundRef.current.setMuted(settings.soundMuted);
  }, [settings.soundMuted]);

  const showNotice = useCallback((text: string, kind: 'ok' | 'err' = 'ok') => {
    setToast({ text, kind });
  }, []);

  useEffect(() => {
    if (!toast) return;
    const id = window.setTimeout(() => setToast(null), 3400);
    return () => window.clearTimeout(id);
  }, [toast]);

  // Load saved programs from IndexedDB on mount
  useEffect(() => {
    listSavedPrograms().then(setSavedPrograms).catch(() => {});
  }, []);

  const isCpuRunning = cpuRef.current.status === 'RUNNING';

  // Persist current workspace session across browser refreshes
  useEffect(() => {
    saveWorkspaceSession({
      programId: activeProgram.id,
      programBuiltIn: activeProgram.builtIn,
      programDescription: activeProgram.description,
      title: activeProgram.name,
      programSource: activeProgram.builtIn ? undefined : activeProgram.source,
      editorSource,
      loadedSource,
      isRunning: isCpuRunning,
    });
  }, [activeProgram, editorSource, loadedSource, isCpuRunning]);

  // Keyboard Arcade Controls (disabled while typing in editor/inputs)
  useEffect(() => {
    // D-pad: arrows / WASD. Action: Space / Enter.
    const mapKey = (code: string): keyof InputState | null => {
      if (code === 'ArrowLeft' || code === 'KeyA') return 'left';
      if (code === 'ArrowRight' || code === 'KeyD') return 'right';
      if (code === 'ArrowUp' || code === 'KeyW') return 'up';
      if (code === 'ArrowDown' || code === 'KeyS') return 'down';
      if (code === 'Space' || code === 'Enter' || code === 'NumpadEnter') return 'action';
      return null;
    };

    const onKeyDown = (e: KeyboardEvent) => {
      soundRef.current.unlock();
      if (isTypingKey(e)) return;
      const takesOver = !e.repeat && !e.ctrlKey && !e.metaKey && !e.altKey && requestAutoplayTakeover();
      if (e.code === 'KeyR' && !e.ctrlKey && !e.metaKey && !e.altKey && !e.repeat) {
        e.preventDefault();
        if (!takesOver) resetRef.current();
        return;
      }
      const mapped = mapKey(e.code);
      if (mapped) {
        e.preventDefault();
        cpuRef.current.setInputs({ [mapped]: true });
        setRenderTick((t) => t + 1);
      }
    };

    const onKeyUp = (e: KeyboardEvent) => {
      const mapped = mapKey(e.code);
      if (mapped) {
        cpuRef.current.setInputs({ [mapped]: false });
        setRenderTick((t) => t + 1);
      }
    };

    window.addEventListener('keydown', onKeyDown);
    window.addEventListener('keyup', onKeyUp);
    return () => {
      window.removeEventListener('keydown', onKeyDown);
      window.removeEventListener('keyup', onKeyUp);
    };
  }, []);

  // Main Emulator Execution Loop
  useEffect(() => {
    type Scheduler = 'animation-frame' | 'timer';
    let scheduled: { kind: Scheduler; id: number } | null = null;
    let lastTime = performance.now();
    let subStepAccumulator = 0;
    let windowFocused = document.hasFocus();
    const inBackground = () => document.hidden || !windowFocused;
    const scheduler = (): Scheduler | null =>
      inBackground() ? (settings.keepRunningInBackground ? 'timer' : null) : 'animation-frame';

    const tick = (now: number) => {
      scheduled = null;
      const kind = scheduler();
      if (kind === null) return;
      const dt = Math.max(0, Math.min(0.1, (now - lastTime) / 1000));
      lastTime = now;
      const cpu = cpuRef.current;

      if (cpu.status === 'RUNNING') {
        const speed = settings.clockSpeed;
        if (speed === '1hz' || speed === '10hz' || speed === '250hz' || speed === '5khz') {
          const rate =
            speed === '1hz' ? 1 : speed === '10hz' ? 10 : speed === '250hz' ? 250 : 5000;
          subStepAccumulator += dt * rate;
          const stepsToRun = Math.floor(subStepAccumulator);
          if (stepsToRun > 0) {
            subStepAccumulator -= stepsToRun;
            for (let i = 0; i < stepsToRun; i++) {
              const out = cpu.step();
              if (out === 'HALTED' || out === 'FAULT') break;
            }
            setRenderTick((t) => t + 1);
          }
        } else if (speed === 'vblank60') {
          cpu.runSlice(150_000);
          setRenderTick((t) => t + 1);
        } else if (speed === 'turbo') {
          for (let f = 0; f < 4; f++) {
            const res = cpu.runSlice(150_000);
            if (res.outcome === 'HALTED' || res.outcome === 'FAULT') break;
          }
          setRenderTick((t) => t + 1);
        }
      }

      // Sound chip: play the register state while running, silence otherwise
      if (cpu.status === 'RUNNING') {
        soundRef.current.update(readSoundChannels(cpu.mem, cpu.layout));
      } else {
        soundRef.current.silence();
      }

      schedule(kind);
    };

    const schedule = (kind: Scheduler) => {
      const id = kind === 'animation-frame'
        ? window.requestAnimationFrame(tick)
        : window.setTimeout(() => tick(performance.now()), 1000 / 60);
      scheduled = { kind, id };
    };

    const cancelScheduled = () => {
      if (!scheduled) return;
      if (scheduled.kind === 'animation-frame') window.cancelAnimationFrame(scheduled.id);
      else window.clearTimeout(scheduled.id);
      scheduled = null;
    };

    // Browsers can stop animation frames in hidden tabs. Use a timer when
    // background play is enabled, keeping the CPU's Run/Pause state intact.
    const syncFocus = () => {
      const kind = scheduler();
      setBackgroundPaused(kind === null);
      if (inBackground()) {
        cpuRef.current.setInputs({ left: false, right: false, up: false, down: false, action: false });
      }
      if (kind === scheduled?.kind) return;
      cancelScheduled();
      if (kind === null) {
        soundRef.current.silence();
      } else {
        lastTime = performance.now();
        schedule(kind);
      }
    };
    const onBlur = () => {
      windowFocused = false;
      syncFocus();
    };
    const onFocus = () => {
      windowFocused = true;
      syncFocus();
    };

    window.addEventListener('blur', onBlur);
    window.addEventListener('focus', onFocus);
    document.addEventListener('visibilitychange', syncFocus);
    syncFocus();
    return () => {
      cancelScheduled();
      window.removeEventListener('blur', onBlur);
      window.removeEventListener('focus', onFocus);
      document.removeEventListener('visibilitychange', syncFocus);
    };
  }, [settings.clockSpeed, settings.keepRunningInBackground]);

  const updateSettings = useCallback((patch: Partial<EmulatorSettings>) => {
    setSettings((prev) => {
      const next = { ...prev, ...patch };
      saveSettings(next);
      return next;
    });
  }, []);

  const compileAndLoad = useCallback(
    (sourceText: string, autoStart: boolean, targetMemSize = settings.memSize): number | null => {
      const res = assemble(sourceText, targetMemSize);
      diagnosticSource.current = sourceText;
      setAsmResult(res);
      if (!res.ok) {
        cpuRef.current.status = 'PAUSED';
        setRenderTick((t) => t + 1);
        showNotice(`Assembly failed with ${res.errors.length} error(s).`, 'err');
        return null;
      }
      const cpu = cpuRef.current;
      if (cpu.layout.memSize !== targetMemSize) {
        cpu.resizeMemory(targetMemSize, res.words);
      }
      cpu.loadProgram(res.words, autoStart);
      loadedAddressToLine.current = res.addressToLine;
      autoplayStateAddress.current = res.symbols.get('AUTOPLAY_STATE');
      setLoadedSource(sourceText);
      setRenderTick((t) => t + 1);
      return res.words.length;
    },
    [settings.memSize, showNotice]
  );

  const assembleAndRun = useCallback((source: string) => {
    const count = compileAndLoad(source, true);
    if (count !== null) {
      showNotice(`Assembled & running (${count.toLocaleString()} words)`);
    }
  }, [compileAndLoad, showNotice]);

  const useAiCodeAndRun = useCallback((source: string) => {
    setEditorSource(source);
    assembleAndRun(source);
  }, [assembleAndRun]);

  const resetAiChat = () => {
    setAiErrorDraft(null);
    setAiRomRevision((revision) => revision + 1);
  };

  const loadProgramNow = (prog: ProgramEntry) => {
    const nextMem = memSizeForProgram(prog, settings.memSize);
    if (nextMem !== settings.memSize) {
      updateSettings({ memSize: nextMem });
    }
    setActiveProgram(prog);
    setEditorSource(prog.source);
    resetAiChat();
    const count = compileAndLoad(prog.source, prog.autoRun ?? true, nextMem);
    if (count !== null) {
      showNotice(`Loaded "${romTitle(prog.source) || prog.name}" (${count.toLocaleString()} words)`);
    }
  };

  /** Update source metadata without resetting the running ROM. */
  const applySourceRewrite = (next: string) => {
    if (next === editorSource) return;
    if (editorSource === loadedSource) {
      setLoadedSource(next);
      const movedLines = next.split('\n').length !== editorSource.split('\n').length;
      const remapped = movedLines ? assemble(next, cpuRef.current.layout.memSize) : null;
      if (remapped?.ok) loadedAddressToLine.current = remapped.addressToLine;
      if (diagnosticSource.current === editorSource) {
        diagnosticSource.current = next;
        if (remapped) setAsmResult(remapped);
      }
    }
    setEditorSource(next);
  };


  const handleSaveLocal = async () => {
    const cleanTitle = programTitle.trim() || 'Untitled SUBLEQ Program';
    const isExistingUserProg = !activeProgram.builtIn;
    const id = isExistingUserProg ? activeProgram.id : `user:${Date.now()}`;
    const withTitle = ensureSourceHasRomTitle(editorSource, cleanTitle);
    const { source } = ensureSourceHasRomIcon(withTitle, activeIcon);
    applySourceRewrite(source);
    const saved = await saveUserProgram({
      id,
      name: cleanTitle,
      description: romDescription(source) || 'Custom SUBLEQ program',
      source,
      builtIn: false,
      autoRun: true,
      preferredMemSize: settings.memSize,
      updatedAt: Date.now(),
    });
    setActiveProgram(saved);
    const all = await listSavedPrograms();
    setSavedPrograms(all);
    showNotice(`Saved "${saved.name}"`);
    return saved;
  };

  const handleSaveCopyLocal = async () => {
    const cleanTitle = `${programTitle.trim() || 'Program'} (Copy)`;
    const withTitle = setSourceRomTitle(editorSource, cleanTitle);
    const { source } = ensureSourceHasRomIcon(withTitle, activeIcon);
    applySourceRewrite(source);
    const saved = await saveUserProgram({
      id: `user:${Date.now()}`,
      name: cleanTitle,
      description: romDescription(source) || 'Saved copy',
      source,
      builtIn: false,
      autoRun: true,
      preferredMemSize: settings.memSize,
      updatedAt: Date.now(),
    });
    setActiveProgram(saved);
    const all = await listSavedPrograms();
    setSavedPrograms(all);
    showNotice(`Saved new copy "${saved.name}"`);
    return saved;
  };

  const handleDeleteSaved = async (id: string) => {
    await deleteUserProgram(id);
    const all = await listSavedPrograms();
    setSavedPrograms(all);
    showNotice('Deleted saved program');
  };

  const loadImportedProgram = (filename: string, imported: ImportedProgramData) => {
    try {
      const nextMem = imported.preferredMemSize ?? settings.memSize;
      if (nextMem !== settings.memSize) {
        updateSettings({ memSize: nextMem });
      }
      const newProg: ProgramEntry = {
        id: `imported:${Date.now()}`,
        name: imported.name,
        description: romDescription(imported.source) || imported.description,
        source: ensureSourceHasRomIcon(
          ensureSourceHasRomTitle(imported.source, imported.name)
        ).source,
        builtIn: false,
        autoRun: true,
        preferredMemSize: nextMem,
        updatedAt: Date.now(),
      };
      setActiveProgram(newProg);
      setEditorSource(newProg.source);
      resetAiChat();
      const count = compileAndLoad(newProg.source, true, nextMem);
      if (count !== null) {
        showNotice(`Imported "${filename}" (${count.toLocaleString()} words)`);
      }
    } catch (err) {
      showNotice(err instanceof Error ? err.message : String(err), 'err');
    }
  };

  // Loading or importing replaces the editor: ask first when it holds unsaved changes
  type PendingLoad = { kind: 'load'; prog: ProgramEntry } |
    { kind: 'import'; filename: string; imported: ImportedProgramData };
  const [pendingLoad, setPendingLoad] = useState<PendingLoad | null>(null);
  const hasUnsavedChanges = editorSource !== activeProgram.source;

  const runLoad = (action: PendingLoad) => {
    if (action.kind === 'load') loadProgramNow(action.prog);
    else loadImportedProgram(action.filename, action.imported);
  };
  const guardLoad = (action: PendingLoad) => {
    if (hasUnsavedChanges) setPendingLoad(action);
    else runLoad(action);
  };
  const importRequest = useRef(0);
  const guardLoadRef = useRef(guardLoad);
  guardLoadRef.current = guardLoad;

  const handleSelectProgram = (prog: ProgramEntry) => {
    importRequest.current += 1;
    guardLoad({ kind: 'load', prog });
  };
  const handleImportFileObject = async (file: File) => {
    const request = ++importRequest.current;
    try {
      const imported = await readImportedFile(file);
      if (request === importRequest.current) {
        guardLoadRef.current({ kind: 'import', filename: file.name, imported });
      }
    } catch (err) {
      if (request === importRequest.current) {
        showNotice(err instanceof Error ? err.message : String(err), 'err');
      }
    }
  };

  const handleExport = (kind: 'asm' | 'subleq' | 'json') => {
    setExportMenuOpen(false);
    const title = programTitle.trim() || 'SUBLEQ Program';
    const slug = slugifyFilename(title);
    const withTitle = ensureSourceHasRomTitle(editorSource, title);
    const exportSource = ensureSourceHasRomIcon(withTitle, activeIcon).source;
    if (kind === 'asm') {
      triggerDownload(`${slug}.asm`, exportSource, 'text/plain');
      showNotice(`Exported ${slug}.asm`);
      return;
    }
    const compiled = assemble(editorSource, settings.memSize);
    if (!compiled.ok) {
      diagnosticSource.current = editorSource;
      setAsmResult(compiled);
      showNotice('Cannot export raw words while assembly has errors. Export as .asm instead.', 'err');
      return;
    }
    if (kind === 'subleq') {
      triggerDownload(
        `${slug}.subleq`,
        `${formatTitleComment(title)}
${formatIconComment(activeIcon)}
${formatRawWords(compiled.words)}`,
        'text/plain'
      );
      showNotice(`Exported ${slug}.subleq (${compiled.words.length} raw words)`);
      return;
    }
    const bundle: ExportBundleJson = {
      format: 'subleq-program-v1',
      name: title,
      description: activeProgram.description,
      memSize: settings.memSize,
      icon: activeIcon,
      source: exportSource,
      words: Array.from(compiled.words),
      exportedAt: new Date().toISOString(),
    };
    triggerDownload(`${slug}.json`, JSON.stringify(bundle, null, 2), 'application/json');
    showNotice(`Exported ${slug}.json`);
  };

  const handleApplyAdvanced = (next: EmulatorSettings): string | null => {
    if (next.memSize === settings.memSize) {
      cpuRef.current.strictReadOnlyMmio = next.strictReadOnlyMmio;
      cpuRef.current.zeroOnOutOfBoundsRead = next.zeroOnOutOfBoundsRead;
      cpuRef.current.watchdogCycles = next.watchdogCycles;
      updateSettings(next);
      return null;
    }

    const compiled = assemble(editorSource, next.memSize);
    diagnosticSource.current = editorSource;
    if (!compiled.ok) {
      setAsmResult(compiled);
      return `Cannot resize memory: ${compiled.errors[0]?.message ?? 'Assembler error'}`;
    }
    try {
      const cpu = cpuRef.current;
      const wasRunning = cpu.status === 'RUNNING';
      cpu.strictReadOnlyMmio = next.strictReadOnlyMmio;
      cpu.watchdogCycles = next.watchdogCycles;
      cpu.resizeMemory(next.memSize, compiled.words);
      cpu.loadProgram(compiled.words, wasRunning);
      cpu.zeroOnOutOfBoundsRead = next.zeroOnOutOfBoundsRead;
      loadedAddressToLine.current = compiled.addressToLine;
      autoplayStateAddress.current = compiled.symbols.get('AUTOPLAY_STATE');
      setAsmResult(compiled);
      setLoadedSource(editorSource);
      setSettings(next);
      saveSettings(next);
      setRenderTick((t) => t + 1);
      showNotice(`RAM set to ${formatBytes(next.memSize)}`);
      return null;
    } catch (err) {
      return err instanceof Error ? err.message : String(err);
    }
  };

  const cpu = cpuRef.current;
  const isDirty = editorSource !== loadedSource;
  const iconLine = findRomIconLine(editorSource);
  const iconWarning =
    iconLine && !iconLine.icon
      ? {
          line: iconLine.line,
          message: `@icon on line ${iconLine.line} needs 9 hex digits (e.g. 89B-0A0-CCC)`,
        }
      : null;

  const toggleRunPause = () => {
    if (cpu.status === 'RUNNING') {
      cpu.status = 'PAUSED';
    } else if (cpu.status === 'FAULT' || cpu.status === 'HALTED') {
      cpu.reset(true);
    } else {
      cpu.status = 'RUNNING';
    }
    setRenderTick((t) => t + 1);
  };

  const handleStepInstruction = () => {
    if (cpu.status === 'RUNNING') {
      cpu.status = 'PAUSED';
    }
    cpu.step();
    setRenderTick((t) => t + 1);
  };

  const handleStepFrame = () => {
    cpu.status = 'PAUSED';
    cpu.runSlice(150_000);
    setRenderTick((t) => t + 1);
  };

  const handleReset = () => {
    const shouldKeepRunning = cpu.status === 'RUNNING';
    cpu.reset(shouldKeepRunning);
    if (shouldKeepRunning) {
      cpu.runSlice(150_000);
    }
    setRenderTick((t) => t + 1);
  };
  // R resets; pressed again on a freshly reset, paused CPU, it runs instead
  resetRef.current = () => {
    if (cpu.status === 'PAUSED' && cpu.cycles === 0) {
      cpu.status = 'RUNNING';
      setRenderTick((t) => t + 1);
    } else {
      handleReset();
    }
  };

  const activeExecLine =
    cpu.pc >= 0 && cpu.pc < asmResult.addressToLine.length
      ? asmResult.addressToLine[cpu.pc] || null
      : null;

  const faultLine =
    cpu.fault && cpu.fault.pc >= 0
      ? loadedAddressToLine.current[cpu.fault.pc] || null
      : null;

  const errorReport = () => {
    const memSize = cpu.layout.memSize;
    const report = [`Program: ${programTitle}`, `RAM: ${formatBytes(memSize)} (${memSize} words)`];
    const fault = cpu.fault;
    if (fault) {
      report.push(
        '',
        `CPU fault: ${fault.title} (${fault.code})`,
        fault.message,
        `Cycle: ${fault.cycle}`,
        `PC: ${fault.pc} (${formatHexAddr(fault.pc, memSize)})`
      );
      if (fault.instruction) {
        const [a, b, c] = fault.instruction;
        report.push(`Instruction: A=${a}, B=${b}, C=${c}`);
      }
      if (fault.operandName) report.push(`Faulting operand: ${fault.operandName}`);
      if (fault.badAddress !== undefined) {
        report.push(`Invalid target: ${fault.badAddress} (${formatHexAddr(fault.badAddress, memSize)})`);
      }
      if (faultLine) {
        const line = loadedSource.split(/\r?\n/)[faultLine - 1];
        report.push(`Loaded source line ${faultLine}:${line === undefined ? '' : ` ${line.trim()}`}`);
      }
    }
    if (asmResult.errors.length) {
      const sourceLines = diagnosticSource.current.split(/\r?\n/);
      report.push('', `Assembler errors (${asmResult.errors.length}):`);
      for (const { line, column, message } of asmResult.errors) {
        report.push(`Line ${line}:${column}: ${message}`);
        if (sourceLines[line - 1]?.trim()) report.push(`  ${sourceLines[line - 1].trim()}`);
      }
    }
    return report.join('\n');
  };

  const copyError = async () => {
    try {
      await navigator.clipboard.writeText(errorReport());
      showNotice('Error details copied');
    } catch {
      showNotice('Could not copy error details', 'err');
    }
  };

  const askAboutError = () => {
    const source = cpu.fault ? loadedSource : diagnosticSource.current;
    const faultSource = source === editorSource ? '' : `\n\nSource at the time of the error:\n\`\`\`asm\n${source}\n\`\`\``;
    setAiErrorDraft({ text: `Help me understand and fix this SUBLEQ error.\n\n${errorReport()}${faultSource}` });
    setIsAiOpen(true);
  };

  return (
    <div
      className={`app-shell ${isDragOver ? 'drag-over' : ''}`}
      onDragOver={(e) => {
        e.preventDefault();
        setIsDragOver(true);
      }}
      onDragLeave={(e) => {
        if (e.currentTarget === e.target) setIsDragOver(false);
      }}
      onDrop={(e) => {
        e.preventDefault();
        setIsDragOver(false);
        const file = e.dataTransfer.files?.[0];
        if (file) handleImportFileObject(file);
      }}
    >
      {/* Top Bar */}
      <header className="topbar">
        <div className="brand">
          <div className="brand-logo">
            <Cpu size={20} />
          </div>
          <div>
            <h1>SUBLEQ-1</h1>
            <p className="brand-sub">One-Instruction Set Computer Emulator</p>
          </div>
        </div>

        <div className="program-bar">
          <div className="icon-editor-anchor">
            <RomIconBadge
              icon={activeIcon}
              size={30}
              onClick={() => setIsIconEditorOpen(true)}
              title="Edit the ROM icon (saved as an @icon line in the code)"
            />
            {isIconEditorOpen && (
              <IconEditor
                icon={activeIcon}
                onApply={(icon) => applySourceRewrite(setSourceRomIcon(editorSource, icon))}
                onClose={() => setIsIconEditorOpen(false)}
              />
            )}
          </div>
          <input
            type="text"
            className="program-title-input"
            value={programTitle}
            onChange={(e) => applySourceRewrite(setSourceRomTitle(editorSource, e.target.value))}
            aria-label="Program Title"
            title="Rename the ROM (writes the @title line in the code)"
          />

          <button
            type="button"
            className="btn-secondary btn-sm"
            onClick={() => setIsLibraryOpen(true)}
          >
            <FolderOpen size={14} /> Load ({BUILTIN_PROGRAMS.length + savedPrograms.length})
          </button>

          {activeProgram.builtIn ? (
            <button
              type="button"
              className="btn-secondary btn-sm"
              onClick={handleSaveCopyLocal}
              title="Built-in ROMs are read-only: save your version as a new local program"
            >
              <Save size={14} /> Save Copy
            </button>
          ) : isActiveSaved ? (
            <div className="split-btn dropdown-wrap">
              <button
                type="button"
                className="btn-secondary btn-sm split-main"
                onClick={handleSaveLocal}
                title="Save in this browser"
              >
                <Save size={14} /> Save
              </button>
              <button
                type="button"
                className="btn-secondary btn-sm split-toggle"
                onClick={() => setSaveMenuOpen((v) => !v)}
                aria-label="More save options"
                aria-expanded={saveMenuOpen}
              >
                ▾
              </button>
              {saveMenuOpen && (
                <div className="dropdown-menu" onMouseLeave={() => setSaveMenuOpen(false)}>
                  <button
                    type="button"
                    onClick={() => {
                      setSaveMenuOpen(false);
                      void handleSaveCopyLocal();
                    }}
                  >
                    <Copy size={13} /> Save Copy
                  </button>
                </div>
              )}
            </div>
          ) : (
            <button
              type="button"
              className="btn-secondary btn-sm"
              onClick={handleSaveLocal}
              title="Save in this browser"
            >
              <Save size={14} /> Save
            </button>
          )}

          <button
            type="button"
            className="btn-secondary btn-sm"
            onClick={() => fileInputRef.current?.click()}
            title="Import .asm, .subleq, .sq, .txt, or .json"
          >
            <Download size={14} /> Import .asm
          </button>
          <input
            ref={fileInputRef}
            type="file"
            accept={ACCEPTED_IMPORT_EXTENSIONS}
            style={{ display: 'none' }}
            onChange={(e) => {
              const f = e.target.files?.[0];
              if (f) handleImportFileObject(f);
              e.target.value = '';
            }}
          />

          <div className="dropdown-wrap">
            <button
              type="button"
              className="btn-secondary btn-sm"
              onClick={() => setExportMenuOpen((v) => !v)}
              aria-expanded={exportMenuOpen}
              aria-controls={exportMenuOpen ? 'export-menu' : undefined}
            >
              <Upload size={14} /> Export ▾
            </button>
            {exportMenuOpen && (
              <div id="export-menu" ref={exportMenuRef} className="dropdown-menu export-menu" onMouseLeave={() => setExportMenuOpen(false)}>
                <button type="button" onClick={() => handleExport('asm')}>
                  Export Assembly (<code>.asm</code>)
                </button>
                <button type="button" onClick={() => handleExport('subleq')}>
                  Export Raw Integers (<code>.subleq</code>)
                </button>
                <button type="button" onClick={() => handleExport('json')}>
                  Export Full Bundle (<code>.json</code>)
                </button>
              </div>
            )}
          </div>

          <button
            type="button"
            className="btn-secondary btn-sm"
            onClick={() => setSettingsView('general')}
            title={`Memory size (${settings.memSize.toLocaleString()} words) & hardware options`}
          >
            <Settings size={14} /> Settings
          </button>
        </div>
      </header>

      {/* Emulator Transport & CPU Registers Strip */}
      <section className="transport-bar" aria-label="Emulator Controls">
        <div className="transport-buttons">
          <button
            type="button"
            className={`btn-transport ${cpu.status === 'RUNNING' ? 'active-run' : 'primary-run'}`}
            onClick={toggleRunPause}
          >
            {cpu.status === 'RUNNING' ? (
              <>
                <Pause size={15} /> Pause
              </>
            ) : (
              <>
                <Play size={15} /> {cpu.status === 'PAUSED' ? 'Run' : 'Restart'}
              </>
            )}
          </button>

          <button
            type="button"
            className="btn-transport"
            onClick={handleStepInstruction}
            title="Execute 1 SUBLEQ instruction"
          >
            <SkipForward size={15} /> Step
          </button>

          <button
            type="button"
            className="btn-transport"
            onClick={handleStepFrame}
            title="Run until next VBlank frame sync"
          >
            <svg
              aria-hidden="true"
              width="15"
              height="15"
              viewBox="0 0 24 24"
              fill="none"
              stroke="currentColor"
              strokeWidth="2"
              strokeLinecap="round"
              strokeLinejoin="round"
            >
              <path d="m3 6 6 6-6 6m8-12 6 6-6 6M21 5v14" />
            </svg>
            {' '}Step Frame
          </button>

          <button
            type="button"
            className="btn-transport"
            onClick={handleReset}
            title="Reset CPU registers, clear VRAM & reload initial RAM image (R; press R again to run)"
          >
            <RotateCcw size={15} /> Reset <kbd className="kbd-hint">R</kbd>
          </button>
        </div>

        <div className="cpu-telemetry mono">
          <span>
            PC:{' '}
            <strong>
              {cpu.pc >= 0 ? `${cpu.pc} (${formatHexAddr(cpu.pc, cpu.layout.memSize)})` : cpu.pc}
            </strong>
          </span>
          {cpu.pc >= 0 && cpu.pc <= cpu.layout.memSize - 3 && (
            <span>
              [A={cpu.mem[cpu.pc]}, B={cpu.mem[cpu.pc + 1]}, C={cpu.mem[cpu.pc + 2]}]
            </span>
          )}
          <span>
            Cycles: <strong>{cpu.cycles.toLocaleString()}</strong>
          </span>
          <span>
            ROM <strong>{formatBytes(asmResult.words.length)}</strong> · RAM{' '}
            <strong>{formatBytes(cpu.layout.memSize)}</strong>
          </span>
        </div>
      </section>

      {/* Hardware Fault & Assembler Diagnostics Banner */}
      <FaultBanner
        cpuFault={cpu.fault}
        asmErrors={asmResult.errors}
        memSize={cpu.layout.memSize}
        faultSourceLine={faultLine}
        onJumpToLine={(line) => setFocusLineReq({ line, nonce: Date.now() })}
        onJumpToAddress={(addr) => setJumpMemReq({ addr, nonce: Date.now() })}
        onCopyError={() => void copyError()}
        onAskAboutError={askAboutError}
        onResetCpu={() => {
          cpu.reset(false);
          setRenderTick((t) => t + 1);
        }}
      />

      {/* Main Workbench */}
      <main className="workbench">
        <RetroDisplay
          cpu={cpu}
          clockRunning={isCpuRunning && !backgroundPaused}
          renderTick={renderTick}
          showPixelGrid={settings.showPixelGrid}
          onToggleGrid={() => updateSettings({ showPixelGrid: !settings.showPixelGrid })}
          clockSpeed={settings.clockSpeed}
          onClockChange={(clockSpeed) => updateSettings({ clockSpeed })}
          soundMuted={settings.soundMuted}
          onToggleSound={() => {
            soundRef.current.unlock();
            updateSettings({ soundMuted: !settings.soundMuted });
          }}
          onInputChange={(patch) => {
            if (Object.values(patch).some(Boolean)) requestAutoplayTakeover();
            cpu.setInputs(patch);
            setRenderTick((t) => t + 1);
          }}
        />

        <CodeEditorPanel
          source={editorSource}
          isDirty={isDirty}
          iconWarning={iconWarning}
          activeExecLine={activeExecLine}
          faultLine={faultLine}
          errors={asmResult.errors}
          focusLineRequest={focusLineReq}
          onChangeSource={setEditorSource}
          onAssembleAndRun={() => assembleAndRun(editorSource)}
          isAiOpen={isAiOpen}
          onToggleAi={() => setIsAiOpen((open) => !open)}
          aiChat={
            <AiAssistPanel
              isOpen={isAiOpen}
              romRevision={aiRomRevision}
              apiKey={settings.aiApiKey}
              model={settings.aiModel}
              source={editorSource}
              errorDraft={aiErrorDraft}
              onUseCodeAndRun={useAiCodeAndRun}
              onOpenSettings={() => setSettingsView('ask-ai')}
            />
          }
          onAssemblePaused={() => {
            const count = compileAndLoad(editorSource, false);
            if (count !== null) {
              showNotice(`Assembled ${count.toLocaleString()} words (Paused at PC=0)`);
            }
          }}
        />

        <MemoryInspector
          cpu={cpu}
          renderTick={renderTick}
          addressToLabels={asmResult.addressToLabels}
          jumpTarget={jumpMemReq}
          onPokeMemory={(addr, val) => {
            cpu.poke(addr, val);
            setRenderTick((t) => t + 1);
          }}
        />
      </main>

      {toast && (
        <div className={`toast toast-${toast.kind}`} role="status">
          {toast.text}
        </div>
      )}

      <ProgramLibraryModal
        isOpen={isLibraryOpen}
        builtInPrograms={BUILTIN_PROGRAMS}
        savedPrograms={savedPrograms}
        activeProgramId={activeProgram.id}
        onClose={() => setIsLibraryOpen(false)}
        onSelectProgram={handleSelectProgram}
        onDeleteSavedProgram={handleDeleteSaved}
      />

      {pendingLoad && (
        <div className="modal-backdrop" onClick={() => setPendingLoad(null)}>
          <div
            className="modal-card"
            role="alertdialog"
            aria-modal="true"
            aria-labelledby="discard-title"
            onClick={(e) => e.stopPropagation()}
            onKeyDown={(e) => {
              e.stopPropagation();
              if (e.key === 'Escape') setPendingLoad(null);
            }}
          >
            <div className="modal-header">
              <h2 id="discard-title">Unsaved changes</h2>
            </div>
            <div className="modal-body">
              <p className="confirm-text">
                “{programTitle}” has changes that aren't saved.{' '}
                {pendingLoad.kind === 'load'
                  ? `Loading “${romTitle(pendingLoad.prog.source) || pendingLoad.prog.name}” will replace them.`
                  : `Importing “${pendingLoad.filename}” will replace them.`}
              </p>
              <div className="modal-footer">
                <button type="button" className="btn-secondary" onClick={() => setPendingLoad(null)} autoFocus>
                  Cancel
                </button>
                <button
                  type="button"
                  className="btn-secondary btn-danger"
                  onClick={() => {
                    const action = pendingLoad;
                    setPendingLoad(null);
                    runLoad(action);
                  }}
                >
                  Discard changes
                </button>
                <button
                  type="button"
                  className="btn-primary"
                  onClick={async () => {
                    const action = pendingLoad;
                    setPendingLoad(null);
                    const saved = await (activeProgram.builtIn ? handleSaveCopyLocal() : handleSaveLocal());
                    if (action.kind === 'load' && action.prog.id === saved.id) {
                      loadProgramNow(saved);
                    } else {
                      runLoad(action);
                    }
                  }}
                >
                  <Save size={14} /> {activeProgram.builtIn ? 'Save a copy first' : 'Save first'}
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      <AdvancedSettingsModal
        isOpen={settingsView !== null}
        highlightAskAi={settingsView === 'ask-ai'}
        settings={settings}
        activeProgramWords={asmResult.words.length}
        onClose={() => setSettingsView(null)}
        onApply={handleApplyAdvanced}
      />
    </div>
  );
};
