import React, { useEffect, useRef, useState } from 'react';
import { Send, Copy, FileInput, GripHorizontal, Settings } from 'lucide-react';
import { GeminiError, GeminiTurn, askGemini, splitReply } from '../ai/gemini';
import { SUBLEQ_GUIDE } from '../ai/subleqGuide';

interface AiAssistPanelProps {
  isOpen: boolean;
  apiKey: string;
  model: string;
  source: string;
  errorDraft: { text: string } | null;
  onUseCode: (code: string) => void;
  onOpenSettings: () => void;
}

interface Message {
  role: 'user' | 'model';
  /** What the user typed (shown); the request also carries the editor code */
  text: string;
}

const QUICK_PROMPTS = [
  'Explain what this program does, section by section.',
  'Find bugs or faults this program could hit.',
  'Write a small new program: a ball bouncing around the screen.',
];

export const AiAssistPanel: React.FC<AiAssistPanelProps> = ({
  isOpen,
  apiKey,
  model,
  source,
  errorDraft,
  onUseCode,
  onOpenSettings,
}) => {
  const [messages, setMessages] = useState<Message[]>([]);
  const [draft, setDraft] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [height, setHeight] = useState<number>();
  const abortRef = useRef<AbortController | null>(null);
  const panelRef = useRef<HTMLElement | null>(null);
  const resizeDrag = useRef<{ pointerId: number; startY: number; startHeight: number } | null>(null);
  const bodyRef = useRef<HTMLDivElement | null>(null);
  const inputRef = useRef<HTMLTextAreaElement | null>(null);

  useEffect(() => {
    if (!errorDraft) return;
    setDraft((current) => {
      if (current.includes(errorDraft.text)) return current;
      return current.trim() ? `${current.trimEnd()}\n\n${errorDraft.text}` : errorDraft.text;
    });
    inputRef.current?.focus();
  }, [errorDraft]);

  useEffect(() => {
    const body = bodyRef.current;
    if (body) body.scrollTop = body.scrollHeight;
  }, [isOpen, messages, busy, error]);

  useEffect(() => () => abortRef.current?.abort(), []);

  if (!isOpen) return null;

  const send = async (prompt: string) => {
    const text = prompt.trim();
    if (!text || busy) return;
    setError(null);
    setDraft('');
    const history = [...messages, { role: 'user' as const, text }];
    setMessages(history);
    setBusy(true);
    const controller = new AbortController();
    abortRef.current = controller;
    // Earlier turns are sent as typed; the latest one also carries the current editor code
    const turns: GeminiTurn[] = history.map((m, i) =>
      i === history.length - 1
        ? { role: 'user', text: `Current program in the editor:\n\`\`\`asm\n${source}\n\`\`\`\n\n${m.text}` }
        : { role: m.role, text: m.text }
    );
    try {
      const reply = await askGemini({ apiKey, model, system: SUBLEQ_GUIDE, turns, signal: controller.signal });
      setMessages((prev) => [...prev, { role: 'model', text: reply }]);
    } catch (err) {
      if ((err as Error)?.name !== 'AbortError') {
        setError(err instanceof GeminiError ? err.message : 'Something went wrong talking to Gemini.');
      }
    } finally {
      setBusy(false);
    }
  };

  return (
    <section
      ref={panelRef}
      id="editor-ai-chat"
      className="ai-panel"
      aria-label="Ask AI chat"
      style={{ height }}
      onKeyDown={(e) => e.stopPropagation()}
    >
      {apiKey && <div className="ai-model-tag mono">{model}</div>}

      <div ref={bodyRef} className="ai-body">
        {!apiKey && (
          <div className="ai-empty">
            Ask AI uses Google's Gemini API with your own free key.{' '}
            <button type="button" className="btn-secondary btn-sm" onClick={onOpenSettings}>
              <Settings size={13} /> Add a key in Settings
            </button>
          </div>
        )}

        {apiKey && messages.length === 0 && (
          <div className="ai-empty">
            Ask about the program in the editor, or ask for a new one.
            <div className="ai-quick">
              {QUICK_PROMPTS.map((q) => (
                <button key={q} type="button" className="btn-chip" onClick={() => void send(q)}>
                  {q}
                </button>
              ))}
            </div>
          </div>
        )}

        {messages.map((m, i) => (
          <div key={i} className={`ai-msg ai-msg-${m.role}`}>
            {m.role === 'user'
              ? m.text
              : splitReply(m.text).map((part, j) =>
                  part.kind === 'text' ? (
                    <p key={j} className="ai-text">
                      {part.content.trim()}
                    </p>
                  ) : (
                    <div key={j} className="ai-code">
                      <pre className="mono">{part.content}</pre>
                      <div className="ai-code-actions">
                        <button
                          type="button"
                          className="btn-primary btn-sm"
                          onClick={() => onUseCode(part.content)}
                          title="Replace the editor code with this (then Assemble to run it)"
                        >
                          <FileInput size={13} /> Use this code
                        </button>
                        <button
                          type="button"
                          className="btn-secondary btn-sm"
                          onClick={() => void navigator.clipboard?.writeText(part.content)}
                        >
                          <Copy size={13} /> Copy
                        </button>
                      </div>
                    </div>
                  )
                )}
          </div>
        ))}
        {busy && <div className="ai-msg ai-msg-model ai-thinking">Thinking…</div>}
        {error && <div className="field-error-box">{error}</div>}
      </div>

      <form
        className="ai-input-row"
        onSubmit={(e) => {
          e.preventDefault();
          void send(draft);
        }}
      >
        <textarea
          ref={inputRef}
          className="input-text ai-input"
          rows={2}
          aria-label="Message for Ask AI"
          value={draft}
          placeholder={apiKey ? 'e.g. "Make the ball faster" (Enter to send, Shift+Enter for a new line)' : 'Add a Gemini key in Settings first'}
          disabled={!apiKey}
          onChange={(e) => setDraft(e.target.value)}
          onKeyDown={(e) => {
            if (e.key === 'Enter' && !e.shiftKey) {
              e.preventDefault();
              void send(draft);
            }
          }}
        />
        <button type="submit" className="btn-primary" disabled={!apiKey || busy || !draft.trim()}>
          <Send size={14} /> Send
        </button>
      </form>
      <button
        type="button"
        className="ai-resize-handle"
        aria-label="Resize Ask AI chat"
        title="Drag or use Up and Down to resize chat"
        onPointerDown={(e) => {
          if (!e.isPrimary || e.button !== 0 || !panelRef.current) return;
          e.currentTarget.setPointerCapture(e.pointerId);
          resizeDrag.current = {
            pointerId: e.pointerId,
            startY: e.clientY,
            startHeight: panelRef.current.getBoundingClientRect().height,
          };
        }}
        onPointerMove={(e) => {
          const drag = resizeDrag.current;
          if (drag?.pointerId !== e.pointerId) return;
          setHeight(Math.max(0, drag.startHeight + e.clientY - drag.startY));
        }}
        onLostPointerCapture={() => { resizeDrag.current = null; }}
        onKeyDown={(e) => {
          if (e.key !== 'ArrowUp' && e.key !== 'ArrowDown') return;
          if (!panelRef.current) return;
          e.preventDefault();
          const step = e.key === 'ArrowUp' ? -24 : 24;
          setHeight(Math.max(0, panelRef.current.getBoundingClientRect().height + step));
        }}
      >
        <GripHorizontal size={16} aria-hidden="true" />
      </button>
    </section>
  );
};
