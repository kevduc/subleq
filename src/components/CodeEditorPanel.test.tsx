// @vitest-environment jsdom
import { cleanup, fireEvent, render } from '@testing-library/react';
import { afterEach, expect, it } from 'vitest';
import { CodeEditorPanel } from './CodeEditorPanel';

afterEach(cleanup);

it('keeps a bounded window of line numbers and syntax while scrolling and jumping', () => {
  const lines = Array.from({ length: 10_000 }, (_, index) => `subleq =STEP, IN_LEFT, later ; line ${index + 1}`);
  lines[9_998] = '.const STEP = 1';
  lines[9_999] = 'later: .word 0';
  const props = {
    source: lines.join('\r\n'),
    isDirty: false,
    iconWarning: null,
    activeExecLine: null,
    faultLine: 9_998,
    errors: [],
    focusLineRequest: null,
    onChangeSource: () => {},
    onAssembleAndRun: () => {},
    onAssemblePaused: () => {},
    isAiOpen: false,
    onToggleAi: () => {},
    aiChat: null,
  };
  const { container, rerender } = render(<CodeEditorPanel {...props} />);
  const textarea = container.querySelector('textarea')!;
  const gutter = () => [...container.querySelectorAll('.gutter-line > span:last-child')].map((el) => Number(el.textContent));
  const code = () => [...container.querySelectorAll('.hl-line')].map((el) => el.textContent);
  Object.defineProperty(textarea, 'clientHeight', { value: 120 });

  expect(textarea.value).toBe(lines.join('\n'));
  expect(gutter()[0]).toBe(1);
  expect(gutter().length).toBeLessThan(30);

  textarea.scrollTop = 4_999 * 20 + 6;
  textarea.scrollLeft = 120;
  fireEvent.scroll(textarea);
  expect(gutter()).toContain(5_000);
  expect(gutter()).not.toContain(1);
  expect(gutter().length).toBeLessThan(30);
  expect(code()).toEqual(gutter().map((line) => lines[line - 1]));
  expect(container.querySelector('.tok-constant')?.textContent).toBe('STEP');
  expect(container.querySelector('.tok-register')?.textContent).toBe('IN_LEFT');
  expect(container.querySelector('.tok-label-ref')?.textContent).toBe('later');
  expect(container.querySelector<HTMLElement>('.editor-surface')?.style.getPropertyValue('--editor-scroll-left')).toBe('120px');

  rerender(<CodeEditorPanel {...props} focusLineRequest={{ line: 9_998, nonce: 1 }} />);
  expect(textarea.value.slice(textarea.selectionStart, textarea.selectionEnd)).toBe(lines[9_997]);
  expect(container.querySelector('.hl-line-err')?.textContent).toBe(lines[9_997]);
  expect(gutter().at(-1)).toBe(10_000);
  expect(code()).toEqual(gutter().map((line) => lines[line - 1]));
});
