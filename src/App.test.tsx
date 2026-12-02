// @vitest-environment jsdom
import { describe, expect, it, beforeAll, vi } from 'vitest';
import { act, cleanup, fireEvent, render, within } from '@testing-library/react';
import { App } from './App';
import { SoundOutput } from './core/soundOutput';
import { listSavedPrograms, loadSettings, saveSettings, saveUserProgram } from './storage/programStore';

beforeAll(() => {
  // Minimal browser APIs jsdom lacks
  (globalThis as any).ResizeObserver ??= class {
    observe() {}
    unobserve() {}
    disconnect() {}
  };
  HTMLCanvasElement.prototype.getContext = (() => null) as any;
  // The emulator's endless frame loop would keep act() from ever settling
  window.requestAnimationFrame = (() => 0) as any;
  window.cancelAnimationFrame = (() => {}) as any;
  // Node's own (flag-gated) localStorage global shadows jsdom's: use an in-memory Storage
  const store = new Map<string, string>();
  const memoryStorage = {
    getItem: (k: string) => (store.has(k) ? store.get(k)! : null),
    setItem: (k: string, v: string) => void store.set(k, String(v)),
    removeItem: (k: string) => void store.delete(k),
    clear: () => store.clear(),
    key: (i: number) => Array.from(store.keys())[i] ?? null,
    get length() {
      return store.size;
    },
  };
  Object.defineProperty(globalThis, 'localStorage', { value: memoryStorage, configurable: true });
});

const topbarIconColors = (container: HTMLElement) =>
  Array.from(container.querySelectorAll('.program-bar .rom-icon-cell')).map(
    (el) => (el as HTMLElement).style.backgroundColor
  );

describe('ROM library onboarding', () => {
  it('highlights Bee Garden on the first opening and remembers an ignored hint', () => {
    cleanup();
    localStorage.clear();
    const firstVisit = render(<App />);
    try {
      const openLibrary = () => fireEvent.click(firstVisit.getByRole('button', { name: /^Load \(/ }));
      openLibrary();
      const beeGarden = firstVisit.getByText('Bee Garden').closest<HTMLElement>('.program-row')!;
      expect(within(beeGarden).getByText('Start here')).toBeTruthy();
      expect(beeGarden.classList.contains('program-row-start')).toBe(true);
      expect(within(beeGarden).getByRole('button', { name: 'Load & Run' }).getAttribute('aria-describedby'))
        .toBe('bee-garden-start-hint');

      fireEvent.click(firstVisit.getByRole('button', { name: 'Close modal' }));
      openLibrary();
      expect(firstVisit.queryByText('Start here')).toBeNull();
    } finally {
      firstVisit.unmount();
    }

    const returnVisit = render(<App />);
    try {
      fireEvent.click(returnVisit.getByRole('button', { name: /^Load \(/ }));
      expect(returnVisit.getByText('Bee Garden')).toBeTruthy();
      expect(returnVisit.queryByText('Start here')).toBeNull();
    } finally {
      returnVisit.unmount();
      localStorage.clear();
    }
  });
});

describe('background pause', () => {
  it('saves the opt-in and runs hidden-tab frames without resetting the current ROM', () => {
    cleanup();
    localStorage.clear();
    const pendingTimers = new Map<number, () => void>();
    let nextTimerId = 1_000_000;
    const setTimeout = window.setTimeout.bind(window);
    const clearTimeout = window.clearTimeout.bind(window);
    const schedule = vi.spyOn(window, 'setTimeout').mockImplementation((callback, delay, ...args) => {
      if (delay !== 1000 / 60 || typeof callback !== 'function') {
        return setTimeout(callback, delay, ...args);
      }
      const id = ++nextTimerId;
      pendingTimers.set(id, () => callback(...args));
      return id;
    });
    const cancel = vi.spyOn(window, 'clearTimeout').mockImplementation((id) => {
      if (id === undefined || !pendingTimers.delete(id)) clearTimeout(id);
    });
    const focus = vi.spyOn(document, 'hasFocus').mockReturnValue(true);
    const hidden = vi.spyOn(document, 'hidden', 'get').mockReturnValue(false);
    const app = render(<App />);
    const cycles = () => app.getByText(/^Cycles:/).querySelector('strong')?.textContent;
    const advanceTimer = () => act(() => {
      const callbacks = [...pendingTimers.values()];
      pendingTimers.clear();
      for (const callback of callbacks) callback();
    });
    try {
      const beforeSettings = cycles();
      expect(beforeSettings).not.toBe('0');
      fireEvent.click(app.getByRole('button', { name: 'Settings' }));
      const toggle = app.getByRole('checkbox', { name: 'Keep running in background' }) as HTMLInputElement;
      expect(toggle.checked).toBe(false);
      fireEvent.click(toggle);
      fireEvent.click(app.getByRole('button', { name: 'Apply' }));
      expect(loadSettings().keepRunningInBackground).toBe(true);
      expect(cycles()).toBe(beforeSettings);

      hidden.mockReturnValue(true);
      fireEvent(document, new Event('visibilitychange'));
      expect(pendingTimers.size).toBe(1);
      advanceTimer();
      expect(cycles()).not.toBe(beforeSettings);
      expect(app.container.querySelector('.status-clock')?.classList.contains('clock-running')).toBe(true);

      fireEvent.click(app.getByRole('button', { name: 'Pause' }));
      const pausedCycles = cycles();
      advanceTimer();
      expect(cycles()).toBe(pausedCycles);

      hidden.mockReturnValue(false);
      fireEvent(document, new Event('visibilitychange'));
      fireEvent.click(app.getByRole('button', { name: 'Run' }));
      const foregroundCycles = cycles();
      expect(pendingTimers.size).toBe(0);
      advanceTimer();
      expect(cycles()).toBe(foregroundCycles);
    } finally {
      app.unmount();
      for (const mock of [schedule, cancel, focus, hidden]) mock.mockRestore();
      localStorage.clear();
    }
  });

  it('stops CPU frames and sound while unfocused or hidden, and respects manual pause', () => {
    cleanup();
    localStorage.clear();
    const pendingFrames = new Map<number, FrameRequestCallback>();
    let nextFrameId = 0;
    const request = vi.spyOn(window, 'requestAnimationFrame').mockImplementation((callback) => {
      const id = ++nextFrameId;
      pendingFrames.set(id, callback);
      return id;
    });
    const cancel = vi.spyOn(window, 'cancelAnimationFrame').mockImplementation((id) => {
      pendingFrames.delete(id);
    });
    const focus = vi.spyOn(document, 'hasFocus').mockReturnValue(true);
    const hidden = vi.spyOn(document, 'hidden', 'get').mockReturnValue(false);
    const silence = vi.spyOn(SoundOutput.prototype, 'silence');
    const app = render(<App />);
    const cycles = () => app.getByText(/^Cycles:/).querySelector('strong')?.textContent;
    const advance = () => {
      act(() => {
        const callbacks = [...pendingFrames.values()];
        pendingFrames.clear();
        for (const callback of callbacks) callback(performance.now());
      });
    };
    try {
      const initialCycles = cycles();
      advance();
      expect(cycles()).not.toBe(initialCycles);
      const runningCycles = cycles();
      fireEvent.keyDown(window, { code: 'ArrowRight' });
      expect(app.container.querySelector('.dpad-right')?.classList.contains('pressed')).toBe(true);

      fireEvent(window, new Event('blur'));
      expect(pendingFrames.size).toBe(0);
      expect(silence).toHaveBeenCalled();
      expect(app.container.querySelector('.dpad-right')?.classList.contains('pressed')).toBe(false);
      expect(app.container.querySelector('.status-clock')?.classList.contains('clock-idle')).toBe(true);
      advance();
      expect(cycles()).toBe(runningCycles);

      hidden.mockReturnValue(true);
      fireEvent(document, new Event('visibilitychange'));
      fireEvent(window, new Event('focus'));
      expect(pendingFrames.size).toBe(0);
      hidden.mockReturnValue(false);
      fireEvent(document, new Event('visibilitychange'));
      expect(pendingFrames.size).toBe(1);
      advance();
      expect(cycles()).not.toBe(runningCycles);

      fireEvent.click(app.getByRole('button', { name: 'Pause' }));
      const pausedCycles = cycles();
      fireEvent(window, new Event('blur'));
      fireEvent(window, new Event('focus'));
      advance();
      expect(cycles()).toBe(pausedCycles);
      expect(app.getByRole('button', { name: 'Run' })).toBeTruthy();
    } finally {
      app.unmount();
      for (const mock of [request, cancel, focus, hidden, silence]) mock.mockRestore();
      localStorage.clear();
    }
  });
});

describe('Ask AI', () => {
  it('highlights Ask AI settings and focuses the key field from the chat shortcut', () => {
    cleanup();
    localStorage.clear();
    const { getByRole, unmount } = render(<App />);
    try {
      fireEvent.click(getByRole('button', { name: 'Ask AI' }));
      fireEvent.click(getByRole('button', { name: 'Add a key in Settings' }));
      const dialog = getByRole('dialog');
      const section = within(dialog).getByRole('region', { name: 'Ask AI' });
      expect(section.classList.contains('settings-section-highlight')).toBe(true);
      expect(document.activeElement).toBe(within(section).getByLabelText('Gemini API key'));

      fireEvent.click(within(dialog).getByRole('button', { name: 'Cancel' }));
      fireEvent.click(getByRole('button', { name: 'Settings' }));
      const regularSection = within(getByRole('dialog')).getByRole('region', { name: 'Ask AI' });
      expect(regularSection.classList.contains('settings-section-highlight')).toBe(false);
    } finally {
      unmount();
      localStorage.clear();
    }
  });

  it('toggles the chat above the code and keeps the draft when hidden', () => {
    cleanup();
    localStorage.clear();
    saveSettings({ ...loadSettings(), aiApiKey: 'test-key' });
    const { getByRole, queryByRole, container, unmount } = render(<App />);
    try {
      const toggle = getByRole('button', { name: 'Ask AI' });
      const editor = container.querySelector('.editor-surface');
      expect(toggle.getAttribute('aria-expanded')).toBe('false');

      fireEvent.click(toggle);
      const chat = getByRole('region', { name: 'Ask AI chat' });
      expect(chat.nextElementSibling).toBe(editor);
      expect(toggle.getAttribute('aria-expanded')).toBe('true');
      fireEvent.change(getByRole('textbox', { name: 'Message for Ask AI' }), {
        target: { value: 'Explain this program' },
      });

      fireEvent.click(toggle);
      expect(queryByRole('region', { name: 'Ask AI chat' })).toBeNull();
      expect(toggle.getAttribute('aria-expanded')).toBe('false');
      fireEvent.click(toggle);
      const draft = getByRole('textbox', { name: 'Message for Ask AI' }) as HTMLTextAreaElement;
      expect(draft.value).toBe('Explain this program');
    } finally {
      unmount();
      localStorage.clear();
    }
  });
});

describe('top bar ROM icon', () => {
  it('follows the @icon line as the code is edited and assembled', async () => {
    localStorage.clear();
    const { container } = render(<App />);
    const editor = container.querySelector('textarea.editor-textarea') as HTMLTextAreaElement;
    const before = topbarIconColors(container);
    expect(before).toHaveLength(9);

    const edited = editor.value.replace(/@icon:\s*[0-9A-F-]+/i, '@icon: 888-888-888');
    expect(edited).not.toBe(editor.value);
    await act(async () => {
      fireEvent.change(editor, { target: { value: edited } });
    });
    const afterEdit = topbarIconColors(container);
    expect(afterEdit).not.toEqual(before);
    expect(new Set(afterEdit).size).toBe(1);

    // Assembling keeps showing the edited icon
    const assembleBtn = Array.from(container.querySelectorAll('button')).find((b) =>
      b.textContent?.includes('Assemble & Run')
    )!;
    await act(async () => {
      fireEvent.click(assembleBtn);
    });
    expect(topbarIconColors(container)).toEqual(afterEdit);
  }, 60_000);

  it('flags a malformed @icon line and jumps to it without hijacking later typing', async () => {
    localStorage.clear();
    const { container } = render(<App />);
    const editor = container.querySelector('textarea.editor-textarea') as HTMLTextAreaElement;
    const broken = editor.value.replace(/@icon:\s*[0-9A-F-]+/i, '@icon: 89B-0A0-CC');
    await act(async () => {
      fireEvent.change(editor, { target: { value: broken } });
    });
    const pill = container.querySelector('.icon-warning-pill') as HTMLButtonElement;
    expect(pill?.textContent).toContain('line 1');

    await act(async () => {
      fireEvent.click(pill);
    });
    expect(editor.selectionStart).toBe(0);
    expect(editor.selectionEnd).toBe(broken.split('\n')[0].length);

    // Typing elsewhere afterwards must not re-select the @icon line
    editor.setSelectionRange(broken.length, broken.length);
    await act(async () => {
      fireEvent.change(editor, { target: { value: broken + '\n; more' } });
    });
    expect(editor.selectionStart).not.toBe(0);

    // Fixing the value clears the warning
    await act(async () => {
      fireEvent.change(editor, { target: { value: broken.replace('89B-0A0-CC', '89B-0A0-CCC') } });
    });
    expect(container.querySelector('.icon-warning-pill')).toBeNull();
  }, 60_000);
});

describe('keyboard focus', () => {
  it('lets a key outside the arcade controls request autoplay takeover', () => {
    cleanup();
    localStorage.clear();
    const { container, getByRole, unmount } = render(<App />);
    try {
      const editor = container.querySelector<HTMLTextAreaElement>('.editor-textarea')!;
      fireEvent.change(editor, {
        target: { value: 'Z, Z, 0\nAUTOPLAY_STATE: .word 1\nZ: .word 0' },
      });
      fireEvent.click(getByRole('button', { name: 'Assemble' }));
      expect(container.querySelector('button[title^="mem[3]"]')?.textContent).toContain('1');
      fireEvent.keyDown(window, { code: 'KeyQ', key: 'q' });
      fireEvent.click(getByRole('button', { name: 'Step' }));
      expect(container.querySelector('button[title^="mem[3]"]')?.textContent).toContain('2');
    } finally {
      unmount();
      localStorage.clear();
    }
  });

  it('pressing Enter to confirm a memory cell edit does not press Action', async () => {
    localStorage.clear();
    const { container } = render(<App />);
    const actionPad = () => container.querySelector('.pad-action') as HTMLElement;
    const cell = container.querySelector('button.mem-cell') as HTMLButtonElement;
    await act(async () => {
      fireEvent.click(cell);
    });
    const input = container.querySelector('.mem-inline-input') as HTMLInputElement;
    expect(input).not.toBeNull();
    await act(async () => {
      fireEvent.change(input, { target: { value: '42' } });
    });
    await act(async () => {
      fireEvent.keyDown(input, { key: 'Enter', code: 'Enter' });
    });
    expect(container.querySelector('.mem-inline-input')).toBeNull(); // edit committed
    expect(actionPad().className).not.toContain('pressed');
  });
});

describe('clock picker', () => {
  it('offers grouped speeds and closes after selecting one', () => {
    cleanup();
    localStorage.clear();
    const { getByRole, queryByRole, unmount } = render(<App />);
    try {
      fireEvent.click(getByRole('button', { name: 'CPU clock speed: 60 fps' }));
      const instructions = getByRole('group', { name: 'Instructions per second' });
      const frames = getByRole('group', { name: 'Frames per second' });
      expect(within(instructions).getByRole('button', { name: '5 kHz' })).toBeTruthy();
      fireEvent.click(within(frames).getByRole('button', { name: '240 fps' }));
      const picker = getByRole('button', { name: 'CPU clock speed: 240 fps' });
      expect(picker.getAttribute('aria-expanded')).toBe('false');
      expect(document.activeElement).toBe(picker);
      expect(queryByRole('group', { name: 'Frames per second' })).toBeNull();
    } finally {
      unmount();
      localStorage.clear();
    }
  });
});

describe('unsaved changes', () => {
  it('reloads the just-saved source and icon when saving before loading the same ROM', async () => {
    cleanup();
    localStorage.clear();
    const source = '; @icon: 888-888-888\n0 0 -1';
    await saveUserProgram({
      id: 'user:reload-test',
      name: 'Reload Test',
      description: '',
      source,
      builtIn: false,
      updatedAt: Date.now(),
    });
    const { container, getByRole, getByText, queryByText } = render(<App />);
    const loadSavedRom = async () => {
      await act(async () => {
        fireEvent.click(getByText(/^Load \(/));
      });
      await act(async () => {
        fireEvent.click(getByRole('button', { name: /^Saved \(/ }));
      });
      await act(async () => {
        const row = getByText('Reload Test').closest<HTMLElement>('.program-row')!;
        fireEvent.click(within(row).getByRole('button', { name: 'Load & Run' }));
      });
    };

    await loadSavedRom();
    const editor = container.querySelector<HTMLTextAreaElement>('.editor-textarea')!;
    expect(editor.value).toBe(source);
    const edited = source.replace('888-888-888', '777-777-777') + '\n; keep this edit';
    fireEvent.change(editor, { target: { value: edited } });
    const editedIcon = topbarIconColors(container);

    await loadSavedRom();
    expect(getByText('Unsaved changes')).toBeTruthy();
    await act(async () => {
      fireEvent.click(getByRole('button', { name: 'Save first' }));
    });

    expect(queryByText('Unsaved changes')).toBeNull();
    expect(editor.value).toBe(edited);
    expect(topbarIconColors(container)).toEqual(editedIcon);
  });

  it('warns before loading another ROM over unsaved edits', async () => {
    cleanup(); // unmount apps rendered by earlier tests
    localStorage.clear();
    const { container, getByText, queryByText } = render(<App />);
    const editor = () => container.querySelector('textarea.editor-textarea') as HTMLTextAreaElement;
    const openLibraryAndLoad = async (name: string) => {
      await act(async () => {
        fireEvent.click(getByText(/^Load \(/));
      });
      const row = Array.from(container.querySelectorAll('.program-row')).find((r) =>
        r.querySelector('.program-name')?.textContent?.startsWith(name)
      )!;
      await act(async () => {
        fireEvent.click(row.querySelector('button')!);
      });
    };

    await act(async () => {
      fireEvent.change(editor(), { target: { value: editor().value + '\n; my edit' } });
    });
    await openLibraryAndLoad('Prism Weaver');
    expect(getByText('Unsaved changes')).toBeTruthy();

    await act(async () => {
      fireEvent.click(getByText('Cancel'));
    });
    expect(editor().value).toContain('; my edit'); // kept

    await openLibraryAndLoad('Prism Weaver');
    await act(async () => {
      fireEvent.click(getByText('Discard changes'));
    });
    expect(queryByText('Unsaved changes')).toBeNull();
    expect(editor().value).toContain('PRISM');
    expect(editor().value).not.toContain('; my edit');

    // no unsaved changes now: loading goes straight through
    await openLibraryAndLoad('Breakout');
    expect(queryByText('Unsaved changes')).toBeNull();
  });
});

describe('ROM icon editor', () => {
  it('writes the painted icon into the code and keeps it when saving a copy', async () => {
    cleanup();
    localStorage.clear();
    const { container, getByText } = render(<App />);
    const editor = container.querySelector('textarea.editor-textarea') as HTMLTextAreaElement;
    await act(async () => {
      fireEvent.click(container.querySelector('.program-bar .rom-icon-grid')!);
    });
    const swatches = container.querySelectorAll('.icon-editor-swatch');
    await act(async () => {
      fireEvent.click(swatches[7]); // white
    });
    await act(async () => {
      fireEvent.click(container.querySelectorAll('.icon-editor-cell')[0]);
    });
    await act(async () => {
      fireEvent.click(getByText('Apply'));
    });
    expect(container.querySelector('.icon-editor')).toBeNull();
    expect(editor.value).toMatch(/@icon:\s*7/);

    const editedSource = editor.value;
    const editedIcon = topbarIconColors(container);
    await act(async () => {
      fireEvent.click(getByText('Save Copy'));
    });
    const [saved] = await listSavedPrograms();
    expect(saved.name).toMatch(/\(Copy\)$/);
    expect(saved.source).toBe(editedSource);
    expect(topbarIconColors(container)).toEqual(editedIcon);
  });
});
