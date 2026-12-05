import React, { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react';
import { Play, HelpCircle, Hammer, FileCode2, Sparkles } from 'lucide-react';
import { AssemblerDiagnostic } from '../core/assembler';
import { collectHighlightSymbols, highlightLine } from '../core/highlight';

const LINE_HEIGHT = 20;
const OVERSCAN_LINES = 8;
const INITIAL_LINE_WINDOW = { start: 0, end: 32 };

interface CodeEditorPanelProps {
  source: string;
  isDirty: boolean;
  iconWarning: { line: number; message: string } | null;
  activeExecLine: number | null;
  faultLine: number | null;
  errors: AssemblerDiagnostic[];
  focusLineRequest: { line: number; nonce: number } | null;
  onChangeSource: (next: string) => void;
  onAssembleAndRun: () => void;
  onAssemblePaused: () => void;
  isAiOpen: boolean;
  onToggleAi: () => void;
  aiChat: React.ReactNode;
}

export const CodeEditorPanel: React.FC<CodeEditorPanelProps> = ({
  source,
  isDirty,
  iconWarning,
  activeExecLine,
  faultLine,
  errors,
  focusLineRequest,
  onChangeSource,
  onAssembleAndRun,
  onAssemblePaused,
  isAiOpen,
  onToggleAi,
  aiChat,
}) => {
  const textareaRef = useRef<HTMLTextAreaElement | null>(null);
  const surfaceRef = useRef<HTMLDivElement | null>(null);
  const [lineWindow, setLineWindow] = useState(INITIAL_LINE_WINDOW);
  const [showSyntaxHelp, setShowSyntaxHelp] = useState(false);
  const helpWrapRef = useRef<HTMLDivElement | null>(null);

  // Close the guide popover on outside click or Escape
  useEffect(() => {
    if (!showSyntaxHelp) return;
    const onPointerDown = (e: PointerEvent) => {
      if (helpWrapRef.current && !helpWrapRef.current.contains(e.target as Node)) {
        setShowSyntaxHelp(false);
      }
    };
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setShowSyntaxHelp(false);
    };
    document.addEventListener('pointerdown', onPointerDown);
    document.addEventListener('keydown', onKey);
    return () => {
      document.removeEventListener('pointerdown', onPointerDown);
      document.removeEventListener('keydown', onKey);
    };
  }, [showSyntaxHelp]);

  const sourceLines = useMemo(() => source.split(/\r\n?|\n/), [source]);
  const highlightSymbols = useMemo(() => collectHighlightSymbols(sourceLines), [sourceLines]);
  const { start, end } = lineWindow;
  const highlighted = useMemo(
    () => sourceLines.slice(start, end).map((line) => highlightLine(line, highlightSymbols)),
    [sourceLines, highlightSymbols, start, end]
  );
  const surfaceStyle = {
    '--editor-line-height': `${LINE_HEIGHT}px`,
    '--editor-window-top': `${start * LINE_HEIGHT}px`,
  } as React.CSSProperties;

  const syncScroll = useCallback(() => {
    const ta = textareaRef.current;
    const surface = surfaceRef.current;
    if (!ta || !surface) return;

    // Move the rendered layers with the native textarea, even between React renders.
    surface.style.setProperty('--editor-scroll-top', `${ta.scrollTop}px`);
    surface.style.setProperty('--editor-scroll-left', `${ta.scrollLeft}px`);
    const firstVisible = Math.max(0, Math.floor(ta.scrollTop / LINE_HEIGHT));
    const nextStart = Math.max(0, firstVisible - OVERSCAN_LINES);
    const visibleLines = Math.ceil(ta.clientHeight / LINE_HEIGHT) + 1;
    const nextEnd = firstVisible + visibleLines + OVERSCAN_LINES;
    setLineWindow((current) => current.start === nextStart && current.end === nextEnd
      ? current
      : { start: nextStart, end: nextEnd });
  }, []);

  useLayoutEffect(() => {
    syncScroll();
  }, [source, syncScroll]);

  useLayoutEffect(() => {
    const ta = textareaRef.current;
    if (!ta || typeof ResizeObserver === 'undefined') return;
    const observer = new ResizeObserver(syncScroll);
    observer.observe(ta);
    return () => observer.disconnect();
  }, [syncScroll]);

  const errorMap = useMemo(() => {
    const map = new Map<number, string>();
    for (const err of errors) {
      if (!map.has(err.line)) {
        map.set(err.line, err.message);
      }
    }
    return map;
  }, [errors]);

  // Jump requests come from the app (fault banner) or locally (icon warning). Only a NEW request
  // moves the selection; depending on `source` here would re-select the line on every keystroke.
  const [localFocus, setLocalFocus] = useState<{ line: number; nonce: number } | null>(null);

  useEffect(() => {
    if (focusLineRequest) setLocalFocus(focusLineRequest);
  }, [focusLineRequest]);

  useEffect(() => {
    if (!localFocus || !textareaRef.current) return;
    const ta = textareaRef.current;
    const lines = ta.value.split('\n');
    const targetIdx = Math.max(0, Math.min(lines.length - 1, localFocus.line - 1));
    let charOffset = 0;
    for (let i = 0; i < targetIdx; i++) {
      charOffset += lines[i].length + 1;
    }
    ta.focus();
    ta.setSelectionRange(charOffset, charOffset + (lines[targetIdx]?.length ?? 0));
    ta.scrollTop = Math.max(0, targetIdx * LINE_HEIGHT - 100);
    syncScroll();
  }, [localFocus, syncScroll]);

  const handleKeyDown = (e: React.KeyboardEvent<HTMLTextAreaElement>) => {
    if ((e.ctrlKey || e.metaKey) && e.key === 'Enter') {
      e.preventDefault();
      onAssembleAndRun();
      return;
    }
    if (e.key === 'Tab') {
      e.preventDefault();
      insertAtCursor(e.currentTarget, '  ');
      return;
    }
    if (e.key === 'Enter' && !e.shiftKey && !e.altKey) {
      // Auto-indent: keep the current line's indentation; after a bare label (`loop:`) indent by 2
      e.preventDefault();
      const ta = e.currentTarget;
      const lineStart = ta.value.lastIndexOf('\n', ta.selectionStart - 1) + 1;
      const before = ta.value.slice(lineStart, ta.selectionStart);
      let indent = before.match(/^[ \t]*/)![0];
      const code = before.replace(/\s*(;|#|\/\/).*$/, '').trim();
      if (/^[A-Za-z_.][A-Za-z0-9_.]*:$/.test(code)) indent += '  ';
      insertAtCursor(ta, '\n' + indent);
    }
  };

  /** Inserts text at the cursor like typing does, so the browser's undo (Ctrl+Z) still works. */
  function insertAtCursor(ta: HTMLTextAreaElement, text: string) {
    ta.focus();
    const inserted = typeof document.execCommand === 'function' && document.execCommand('insertText', false, text);
    if (!inserted) {
      const { selectionStart: start, selectionEnd: end, value } = ta;
      onChangeSource(value.slice(0, start) + text + value.slice(end));
      requestAnimationFrame(() => {
        ta.selectionStart = ta.selectionEnd = start + text.length;
      });
    }
  }

  return (
    <div className={isAiOpen ? 'editor-card editor-card-with-chat' : 'editor-card'}>
      <div className="editor-toolbar">
        <div className="editor-title-group">
          <span className="panel-heading panel-heading-icon">
            <FileCode2 size={14} /> SUBLEQ .ASM / RAW INSTRUCTION EDITOR
          </span>
          <div ref={helpWrapRef} className={`help-wrap ${showSyntaxHelp ? 'open' : ''}`}>
            <button
              type="button"
              className={`btn-help ${showSyntaxHelp ? 'active' : ''}`}
              onClick={() => setShowSyntaxHelp((v) => !v)}
              aria-label="ISA & .asm Guide"
              aria-expanded={showSyntaxHelp}
            >
              <HelpCircle size={16} />
            </button>
            <span className="help-tooltip" role="tooltip">
              ISA &amp; .asm Guide
            </span>
            {showSyntaxHelp && (
              <div className="syntax-help-drawer syntax-help-popover" role="dialog" aria-label="ISA & .asm Guide">
                <div>
                  <strong>1 Instruction Only:</strong> <code>A, B, C</code> computes{' '}
                  <code>mem[B] = mem[B] - mem[A]</code>; if <code>mem[B] &lt;= 0</code> jumps to{' '}
                  <code>C</code>, else advances <code>PC + 3</code>. Omitting <code>C</code> (
                  <code>A, B</code>) falls through to <code>PC + 3</code>. Jump to{' '}
                  <code>HALT</code> (<code>-1</code>) to stop cleanly. The <code>subleq</code>{' '}
                  mnemonic is optional.
                </div>
                <div>
                  <strong>Raw or Assembly:</strong> Paste raw space-separated integers (
                  <code>9 10 3 ...</code>) OR use labels (<code>loop:</code>), expressions (
                  <code>VRAM + 64</code>, <code>op + 1</code>), <code>.const</code>,{' '}
                  <code>.word</code>, <code>.fill</code>, <code>.org</code>. A bare 2-item line is
                  an instruction, so write 2-word data as <code>.word 5, 7</code>.
                </div>
                <div>
                  <strong>Literals:</strong> operands are addresses, so a value needs a memory cell.{' '}
                  <code>=expr</code> creates one for you (stored once after the program):{' '}
                  <code>=-5, count</code> adds 5 to <code>count</code>, <code>=1, count</code>{' '}
                  subtracts 1.
                </div>
                <div>
                  <strong>Built-in Symbols:</strong> <code>VRAM</code> (32×32 colors 0..15),{' '}
                  <code>IN_LEFT</code>, <code>IN_RIGHT</code>, <code>IN_UP</code>,{' '}
                  <code>IN_DOWN</code>, <code>IN_ACTION</code> (1 while held),{' '}
                  <code>IN_RANDOM</code>, <code>SYNC_VBLANK</code> (write to wait for the next
                  frame), <code>MEM_SIZE</code>, <code>HALT</code>.
                </div>
                <div>
                  <strong>Moving pixels:</strong> calculate <code>VRAM + 32 * y + x</code> and
                  patch the actual instruction words. Set <code>draw + 1</code> for{' '}
                  <code>draw: =-7, 0</code>. To clear, patch both operands of <code>erase: 0, 0</code>.
                  Draw the pixel, wait for VBlank, then erase and move.
                </div>
                <div>
                  <strong>Sound Chip:</strong> 3 square-wave channels, <code>SND0</code>..
                  <code>SND2</code>. <code>SNDn_NOTE</code> = piano key 1..88 (49 = A4 440 Hz,
                  0 = silent), <code>SNDn_VOL</code> = 0..15, <code>SNDn_LEN</code> = frames until
                  the chip silences the channel by itself (0 = hold). E.g. a short beep:{' '}
                  <code>SND0_NOTE, SND0_NOTE</code> · <code>NEG_52, SND0_NOTE</code> ·{' '}
                  <code>SND0_VOL, SND0_VOL</code> · <code>NEG_12, SND0_VOL</code> ·{' '}
                  <code>SND0_LEN, SND0_LEN</code> · <code>NEG_6, SND0_LEN</code>.
                </div>
                <div>
                  <strong>ROM Metadata:</strong> comment lines travel with the code.{' '}
                  <code>; @title: My ROM</code> sets the ROM name.{' '}
                  <code>; @icon: 89B-0A0-CCC</code> sets the 3×3 icon (9 palette colors, row by
                  row, hex 0..F); <code>; @desc: ...</code> sets the description.
                </div>
              </div>
            )}
          </div>
          {isDirty && <span className="dirty-pill">Unassembled edits</span>}
          {iconWarning && (
            <button
              type="button"
              className="dirty-pill icon-warning-pill"
              onClick={() => setLocalFocus({ line: iconWarning.line, nonce: Date.now() })}
              title="Jump to the @icon line"
            >
              {iconWarning.message}
            </button>
          )}
        </div>
        <div className="editor-actions">
          <button
            type="button"
            className="btn-secondary btn-sm ai-toggle"
            onClick={onToggleAi}
            onKeyDown={(e) => e.stopPropagation()}
            aria-expanded={isAiOpen}
            aria-controls={isAiOpen ? 'editor-ai-chat' : undefined}
            title="Ask AI (Gemini) about this program, or to write one"
          >
            <Sparkles size={13} /> Ask AI
          </button>
          <button
            type="button"
            className="btn-secondary btn-sm"
            onClick={onAssemblePaused}
            title="Assemble into RAM and pause at PC=0"
          >
            <Hammer size={13} /> Assemble
          </button>
          <button
            type="button"
            className="btn-primary btn-sm"
            onClick={onAssembleAndRun}
            title="Assemble into RAM and run immediately (Ctrl+Enter)"
          >
            <span className="icon-combo" aria-hidden="true">
              <Hammer size={13} />
              <Play size={13} />
            </span>
            Assemble &amp; Run
          </button>
        </div>
      </div>

      {aiChat}

      <div ref={surfaceRef} className="editor-surface" style={surfaceStyle}>
        <div className="editor-gutter" aria-hidden="true">
          <div className="editor-lines">
            {highlighted.map((_, idx) => {
              const lineNum = start + idx + 1;
              const errMsg = errorMap.get(lineNum);
              const isExec = activeExecLine === lineNum;
              const isFault = faultLine === lineNum;
              return (
                <div
                  key={lineNum}
                  className={`gutter-line ${isExec ? 'gutter-exec' : ''} ${
                    isFault || errMsg ? 'gutter-err' : ''
                  }`}
                  title={errMsg}
                >
                  <span className="gutter-marker">
                    {isFault || errMsg ? '!' : isExec ? '▶' : ''}
                  </span>
                  <span>{lineNum}</span>
                </div>
              );
            })}
          </div>
        </div>

        <div className="editor-code">
          <div className="editor-highlight mono" aria-hidden="true">
            <div className="editor-lines">
              {highlighted.map((tokens, idx) => {
                const lineNum = start + idx + 1;
                const isErr = faultLine === lineNum || errorMap.has(lineNum);
                const isExec = activeExecLine === lineNum;
                return (
                  <div
                    key={lineNum}
                    className={`hl-line ${isErr ? 'hl-line-err' : isExec ? 'hl-line-exec' : ''}`}
                  >
                    {tokens.map((tok, k) =>
                      tok.kind === 'plain' ? (
                        tok.text
                      ) : (
                        <span key={k} className={`tok-${tok.kind}`}>
                          {tok.text}
                        </span>
                      )
                    )}
                  </div>
                );
              })}
            </div>
          </div>
          <textarea
            ref={textareaRef}
            className="editor-textarea mono"
            value={source}
            wrap="off"
            spellCheck={false}
            autoCapitalize="off"
            autoCorrect="off"
            onScroll={syncScroll}
            onChange={(e) => onChangeSource(e.target.value)}
            onKeyDown={handleKeyDown}
          />
        </div>
      </div>
    </div>
  );
};
