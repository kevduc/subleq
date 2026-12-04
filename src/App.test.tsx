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

it('faults on invalid reads by default and applies the opt-in across reloads', () => {
  cleanup();
  localStorage.clear();
  const app = render(<App />);
  try {
    const editor = app.container.querySelector<HTMLTextAreaElement>('.editor-textarea')!;
    fireEvent.change(editor, { target: { value: 'MEM_SIZE, slot, HALT\nslot: .word 0' } });
    const assemble = () => fireEvent.click(app.getByRole('button', { name: 'Assemble' }));
    const step = () => fireEvent.click(app.getByRole('button', { name: 'Step' }));
    assemble();
    step();
    expect(app.getByRole('button', { name: 'Copy error' })).toBeTruthy();

    assemble();
    fireEvent.click(app.getByRole('button', { name: 'Settings' }));
    const toggle = app.getByRole('checkbox', { name: 'Return zero for out-of-bounds reads' }) as HTMLInputElement;
    expect(toggle.checked).toBe(false);
    fireEvent.click(toggle);
    fireEvent.click(app.getByRole('button', { name: 'Apply' }));
    expect(loadSettings().zeroOnOutOfBoundsRead).toBe(true);
    step();
    expect(app.queryByRole('button', { name: 'Copy error' })).toBeNull();

    app.unmount();
    const reopened = render(<App />);
    try {
      fireEvent.click(reopened.getByRole('button', { name: 'Step' }));
      expect(reopened.queryByRole('button', { name: 'Copy error' })).toBeNull();
    } finally {
      reopened.unmount();
    }
  } finally {
    app.unmount();
    localStorage.clear();
  }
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
  it('lets users set up a text model from an error while excluding image models', async () => {
    cleanup();
    localStorage.clear();
    vi.stubGlobal('fetch', vi.fn(async () => new Response(JSON.stringify({
      models: [
        { name: 'models/gemini-2.5-flash', supportedGenerationMethods: ['generateContent'] },
        { name: 'models/gemini-2.5-pro', supportedGenerationMethods: ['generateContent'] },
        { name: 'models/nano-banana-pro-preview', supportedGenerationMethods: ['generateContent'] },
      ],
    }))));
    const app = render(<App />);
    try {
      const editor = app.container.querySelector<HTMLTextAreaElement>('.editor-textarea')!;
      fireEvent.change(editor, { target: { value: 'missing_symbol, 0, -1' } });
      fireEvent.click(app.getByRole('button', { name: 'Assemble' }));
      fireEvent.click(app.getByRole('button', { name: 'Ask AI about error' }));
      fireEvent.click(app.getByRole('button', { name: 'Add a key in Settings' }));
      fireEvent.change(app.getByLabelText('Gemini API key'), { target: { value: 'test-key' } });
      const model = await app.findByLabelText('Model', {}, { timeout: 5000 });
      expect(app.container.querySelector('#ai-model-options option[value="nano-banana-pro-preview"]')).toBeNull();
      const apply = app.getByRole('button', { name: 'Apply' }) as HTMLButtonElement;
      fireEvent.change(model, { target: { value: 'nano-banana-pro-preview' } });
      expect(apply.disabled).toBe(true);
      fireEvent.change(model, { target: { value: 'gemini-2.5-flash' } });
      expect(apply.disabled).toBe(false);
      fireEvent.click(apply);
      expect(app.queryByRole('dialog')).toBeNull();
      expect(loadSettings().aiApiKey).toBe('test-key');
      const draft = app.getByRole('textbox', { name: 'Message for Ask AI' }) as HTMLTextAreaElement;
      expect(draft.value).toContain('missing_symbol, 0, -1');
    } finally {
      app.unmount();
      vi.unstubAllGlobals();
      localStorage.clear();
    }
  });

  it('shows the only compatible model as read-only and saves it on Apply', async () => {
    cleanup();
    localStorage.clear();
    saveSettings({ ...loadSettings(), aiModel: 'gemini-2.5-flash' });
    vi.stubGlobal('fetch', vi.fn(async () => new Response(JSON.stringify({
      models: [
        { name: 'models/gemini-2.5-pro', supportedGenerationMethods: ['generateContent'] },
        { name: 'models/nano-banana-pro-preview', supportedGenerationMethods: ['generateContent'] },
      ],
    }))));
    const app = render(<App />);
    try {
      fireEvent.click(app.getByRole('button', { name: 'Settings' }));
      fireEvent.change(app.getByLabelText('Gemini API key'), { target: { value: 'test-key' } });
      const model = await app.findByLabelText('Model', {}, { timeout: 5000 }) as HTMLInputElement;
      expect(model.value).toBe('gemini-2.5-pro');
      expect(model.readOnly).toBe(true);
      expect(model.list).toBeNull();
      fireEvent.click(app.getByRole('button', { name: 'Apply' }));
      expect(loadSettings().aiModel).toBe('gemini-2.5-pro');
    } finally {
      app.unmount();
      vi.unstubAllGlobals();
      localStorage.clear();
    }
  });

  it('copies every assembler error and puts the same report in a draft before sending', async () => {
    cleanup();
    localStorage.clear();
    saveSettings({ ...loadSettings(), aiApiKey: 'test-key' });
    const clipboard = Object.getOwnPropertyDescriptor(navigator, 'clipboard');
    const writeText = vi.fn(async (_text: string) => {});
    Object.defineProperty(navigator, 'clipboard', { configurable: true, value: { writeText } });
    const fetchMock = vi.fn(async (_url: string, _request: RequestInit) =>
      new Response(JSON.stringify({ candidates: [{ content: { parts: [{ text: 'A diagnosis' }] } }] }))
    );
    vi.stubGlobal('fetch', fetchMock);
    const app = render(<App />);
    try {
      const editor = app.container.querySelector<HTMLTextAreaElement>('.editor-textarea')!;
      const source = Array.from({ length: 8 }, (_, i) => `missing_symbol_${i + 1}, 0, -1`).join('\n');
      fireEvent.change(editor, { target: { value: source } });
      fireEvent.click(app.getByRole('button', { name: 'Assemble' }));
      await act(async () => { fireEvent.click(app.getByRole('button', { name: 'Copy error' })); });
      const report = writeText.mock.calls[0][0];
      expect(report).toContain('Assembler errors (8)');
      expect(report).toContain('Line 8:1');
      expect(report).toContain('missing_symbol_8, 0, -1');

      fireEvent.click(app.getByRole('button', { name: 'Ask AI about error' }));
      const draft = app.getByRole('textbox', { name: 'Message for Ask AI' }) as HTMLTextAreaElement;
      expect(draft.value).toContain(report);
      expect(fetchMock).not.toHaveBeenCalled();
      await act(async () => { fireEvent.click(app.getByRole('button', { name: 'Send' })); });
      const request = JSON.parse(fetchMock.mock.calls[0][1].body as string);
      expect(request.contents[0].parts[0].text).toContain(report);
    } finally {
      app.unmount();
      if (clipboard) Object.defineProperty(navigator, 'clipboard', clipboard);
      else Reflect.deleteProperty(navigator, 'clipboard');
      vi.unstubAllGlobals();
      localStorage.clear();
    }
  });

  it('copies the faulting instruction, operand, address, cycle and loaded source line', async () => {
    cleanup();
    localStorage.clear();
    const clipboard = Object.getOwnPropertyDescriptor(navigator, 'clipboard');
    const writeText = vi.fn(async (_text: string) => {});
    Object.defineProperty(navigator, 'clipboard', { configurable: true, value: { writeText } });
    const app = render(<App />);
    try {
      const editor = app.container.querySelector<HTMLTextAreaElement>('.editor-textarea')!;
      fireEvent.change(editor, { target: { value: '0, 999999, -1' } });
      fireEvent.click(app.getByRole('button', { name: 'Assemble' }));
      fireEvent.click(app.getByRole('button', { name: 'Step' }));
      await act(async () => { fireEvent.click(app.getByRole('button', { name: 'Copy error' })); });
      const report = writeText.mock.calls[0][0];
      expect(report).toContain('(MEM_WRITE_OOB)');
      expect(report).toContain('Cycle: 0');
      expect(report).toContain('PC: 0 (0x0000)');
      expect(report).toContain('Instruction: A=0, B=999999, C=-1');
      expect(report).toContain('Faulting operand: B');
      expect(report).toContain('Invalid target: 999999');
      expect(report).toContain('Loaded source line 1: 0, 999999, -1');
    } finally {
      app.unmount();
      if (clipboard) Object.defineProperty(navigator, 'clipboard', clipboard);
      else Reflect.deleteProperty(navigator, 'clipboard');
      localStorage.clear();
    }
  });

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
      const keyInput = within(section).getByLabelText('Gemini API key') as HTMLInputElement;
      expect(document.activeElement).toBe(keyInput);
      expect(keyInput.type).toBe('text');

      fireEvent.click(within(dialog).getByRole('button', { name: 'Cancel' }));
      fireEvent.click(getByRole('button', { name: 'Settings' }));
      const regularSection = within(getByRole('dialog')).getByRole('region', { name: 'Ask AI' });
      expect(regularSection.classList.contains('settings-section-highlight')).toBe(false);
    } finally {
      unmount();
      localStorage.clear();
    }
  });

  it('renders safe Markdown and assembles and runs a code block when clicked', async () => {
    cleanup();
    localStorage.clear();
    saveSettings({ ...loadSettings(), aiApiKey: 'test-key' });
    const source = '; @title: Test Pixel\n=-7, VRAM\n=1, SYNC_VBLANK, 3\n';
    const text = [
      '## Drawing',
      '**Paint** the pixel. [Docs](https://example.com/) [Unsafe](javascript:alert%281%29)',
      '![Tracking](https://example.com/pixel.png)',
      '<img src="https://example.com/raw.png" onerror="alert(1)">',
      `\`\`\`asm\n${source}\`\`\``,
    ].join('\n\n');
    vi.stubGlobal('fetch', vi.fn(async () => new Response(JSON.stringify({
      candidates: [{ content: { parts: [{ text }] } }],
    }))));
    const app = render(<App />);
    try {
      fireEvent.click(app.getByRole('button', { name: 'Ask AI' }));
      const chat = within(app.getByRole('region', { name: 'Ask AI chat' }));
      fireEvent.change(chat.getByRole('textbox', { name: 'Message for Ask AI' }), { target: { value: 'Draw a pixel' } });
      fireEvent.click(chat.getByRole('button', { name: 'Send' }));
      const run = await chat.findByRole('button', { name: 'Use this code & run' }, { timeout: 5000 });
      expect(chat.getByRole('heading', { name: 'Drawing' })).toBeTruthy();
      expect(chat.getByText('Paint').tagName).toBe('STRONG');
      expect(chat.getByRole('link', { name: 'Docs' }).getAttribute('href')).toBe('https://example.com/');
      expect(chat.queryByRole('link', { name: 'Unsafe' })).toBeNull();
      expect(app.container.querySelector('.ai-markdown img')).toBeNull();
      fireEvent.click(run);
      expect(app.container.querySelector<HTMLTextAreaElement>('.editor-textarea')?.value).toBe(source);
      expect(app.getByText(/Assembled & running/)).toBeTruthy();
      expect(app.getByRole('button', { name: 'Pause' })).toBeTruthy();
    } finally {
      app.unmount();
      vi.unstubAllGlobals();
      localStorage.clear();
    }
  });

  it('clears the chat and aborts the previous request when another ROM loads', async () => {
    cleanup();
    localStorage.clear();
    saveSettings({ ...loadSettings(), aiApiKey: 'test-key' });
    const reply = (text: string) => new Response(JSON.stringify({ candidates: [{ content: { parts: [{ text }] } }] }));
    let resolveLateReply!: (response: Response) => void;
    const lateReply = new Promise<Response>((resolve) => { resolveLateReply = resolve; });
    const fetchMock = vi.fn<typeof fetch>()
      .mockResolvedValueOnce(reply('Notes about the previous ROM'))
      .mockReturnValueOnce(lateReply);
    vi.stubGlobal('fetch', fetchMock);
    const app = render(<App />);
    try {
      fireEvent.click(app.getByRole('button', { name: 'Ask AI' }));
      const chat = within(app.getByRole('region', { name: 'Ask AI chat' }));
      const input = chat.getByRole('textbox', { name: 'Message for Ask AI' }) as HTMLTextAreaElement;
      const send = (value: string) => {
        fireEvent.change(input, { target: { value } });
        fireEvent.click(chat.getByRole('button', { name: 'Send' }));
      };
      send('Explain this ROM');
      await chat.findByText('Notes about the previous ROM', {}, { timeout: 5000 });
      send('Give more details');
      const signal = fetchMock.mock.calls[1][1]?.signal;
      expect(signal?.aborted).toBe(false);
      fireEvent.change(input, { target: { value: 'Unsent draft' } });

      fireEvent.click(app.getByRole('button', { name: /^Load \(/ }));
      const row = app.getByText('Bee Garden').closest<HTMLElement>('.program-row')!;
      fireEvent.click(within(row).getByRole('button', { name: 'Load & Run' }));

      expect(signal?.aborted).toBe(true);
      expect(input.value).toBe('');
      expect(chat.queryByText('Notes about the previous ROM')).toBeNull();
      expect(chat.getByRole('button', { name: 'Explain what this program does, section by section.' })).toBeTruthy();
      await act(async () => { resolveLateReply(reply('Late response from the previous ROM')); });
      expect(chat.queryByText('Late response from the previous ROM')).toBeNull();
    } finally {
      app.unmount();
      vi.unstubAllGlobals();
      localStorage.clear();
    }
  });

  it('toggles the chat in the editor and keeps the draft and resized height when hidden', () => {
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
      vi.spyOn(chat, 'getBoundingClientRect').mockReturnValue(new DOMRect(0, 0, 240, 240));
      fireEvent.keyDown(getByRole('button', { name: 'Resize Ask AI chat' }), { key: 'ArrowDown' });
      expect(chat.style.height).toBe('264px');
      fireEvent.change(getByRole('textbox', { name: 'Message for Ask AI' }), {
        target: { value: 'Explain this program' },
      });

      fireEvent.click(toggle);
      expect(queryByRole('region', { name: 'Ask AI chat' })).toBeNull();
      expect(toggle.getAttribute('aria-expanded')).toBe('false');
      fireEvent.click(toggle);
      const draft = getByRole('textbox', { name: 'Message for Ask AI' }) as HTMLTextAreaElement;
      expect(draft.value).toBe('Explain this program');
      expect(getByRole('region', { name: 'Ask AI chat' }).style.height).toBe('264px');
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
    const iconStart = broken.indexOf('; @icon:');
    const iconLine = broken.slice(0, iconStart).split('\n').length;
    expect(pill?.textContent).toContain(`line ${iconLine}`);

    await act(async () => {
      fireEvent.click(pill);
    });
    expect(editor.selectionStart).toBe(iconStart);
    expect(editor.selectionEnd).toBe(broken.indexOf('\n', iconStart));

    // Typing elsewhere afterwards must not re-select the @icon line
    editor.setSelectionRange(broken.length, broken.length);
    await act(async () => {
      fireEvent.change(editor, { target: { value: broken + '\n; more' } });
    });
    expect(editor.selectionStart).not.toBe(iconStart);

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

  it('saves an inline memory edit with Enter and restores focus to that cell', async () => {
    localStorage.clear();
    const { container } = render(<App />);
    const actionPad = () => container.querySelector('.pad-action') as HTMLElement;
    const cell = container.querySelector('button.mem-cell') as HTMLButtonElement;
    await act(async () => {
      fireEvent.click(cell);
    });
    const input = container.querySelector('.mem-inline-input') as HTMLInputElement;
    expect(input).not.toBeNull();
    expect(input.closest('.mem-cell-editor')).not.toBeNull();
    await act(async () => {
      fireEvent.change(input, { target: { value: '42' } });
    });
    await act(async () => {
      fireEvent.keyDown(input, { key: 'Enter', code: 'Enter' });
    });
    expect(container.querySelector('.mem-inline-input')).toBeNull(); // edit committed
    expect(document.activeElement).toBe(container.querySelector('[data-memory-address="0"]'));
    expect(document.activeElement?.textContent).toContain('42');
    expect(actionPad().className).not.toContain('pressed');

    const nextCell = container.querySelector('[data-memory-address="1"]') as HTMLButtonElement;
    fireEvent.click(nextCell);
    const nextInput = container.querySelector('.mem-inline-input') as HTMLInputElement;
    fireEvent.keyDown(nextInput, { key: 'Escape', code: 'Escape' });
    expect(document.activeElement).toBe(container.querySelector('[data-memory-address="1"]'));
    expect(container.querySelector('.mem-inline-input')).toBeNull();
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
  it('rejects binary imports before prompting to discard the current draft', async () => {
    cleanup();
    localStorage.clear();
    const app = render(<App />);
    try {
      const editor = app.container.querySelector<HTMLTextAreaElement>('.editor-textarea')!;
      const draft = `${editor.value}\n; unsaved draft`;
      fireEvent.change(editor, { target: { value: draft } });
      const input = app.container.querySelector<HTMLInputElement>('input[type=file]')!;
      const binary = new File([], 'renamed.asm');
      Object.defineProperty(binary, 'arrayBuffer', {
        value: async () => Uint8Array.of(0x89, 0x50, 0x4e, 0x47).buffer,
      });
      fireEvent.change(input, { target: { files: [binary] } });
      expect(await app.findByText(/Cannot import "renamed.asm"/)).toBeTruthy();
      expect(app.queryByText('Unsaved changes')).toBeNull();
      expect(editor.value).toBe(draft);
    } finally {
      app.unmount();
      localStorage.clear();
    }
  });

  it('reloads the just-saved source, title and icon when saving before loading the same ROM', async () => {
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
    const title = getByRole('textbox', { name: 'Program Title' }) as HTMLInputElement;
    expect(title.value).toBe('Reload Test');
    fireEvent.change(title, { target: { value: 'New ' } });
    expect(title.value).toBe('New ');
    expect(editor.value).toMatch(/^; @title: New /);
    fireEvent.change(title, { target: { value: 'New $&' } });
    expect(editor.value).toContain('; @title: New $&');
    const edited = editor.value.replace('New $&', 'A New Title').replace('888-888-888', '777-777-777') + '\n; keep this edit';
    fireEvent.change(editor, { target: { value: edited } });
    expect(title.value).toBe('A New Title');
    const editedIcon = topbarIconColors(container);

    await loadSavedRom();
    expect(getByText('Unsaved changes')).toBeTruthy();
    await act(async () => {
      fireEvent.click(getByRole('button', { name: 'Save first' }));
    });

    expect(queryByText('Unsaved changes')).toBeNull();
    expect(editor.value).toBe(edited);
    expect(title.value).toBe('A New Title');
    expect((await listSavedPrograms())[0].name).toBe(title.value);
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
    expect(saved.source).toBe(editedSource.replace(/^; @title: .*$/m, `; @title: ${saved.name}`));
    expect(topbarIconColors(container)).toEqual(editedIcon);
  });
});
