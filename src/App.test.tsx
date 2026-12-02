// @vitest-environment jsdom
import { describe, expect, it, beforeAll } from 'vitest';
import { act, cleanup, fireEvent, render } from '@testing-library/react';
import { App } from './App';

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

describe('unsaved changes', () => {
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
  it('paints a cell and writes the @icon line into the code', async () => {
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
  });
});
