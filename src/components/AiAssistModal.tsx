import React, { useEffect, useRef, useState } from 'react';
import { Sparkles, X, Send, Copy, FileInput, Settings } from 'lucide-react';
import { GeminiError, GeminiTurn, askGemini, splitReply } from '../ai/gemini';
import { SUBLEQ_GUIDE } from '../ai/subleqGuide';

interface AiAssistModalProps {
  isOpen: boolean;
  apiKey: string;
  model: string;
  source: string;
  onClose: () => void;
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

export const AiAssistModal: React.FC<AiAssistModalProps> = ({
  isOpen,
  apiKey,
  model,
  source,
  onClose,
  onUseCode,
  onOpenSettings,
}) => {
  const [messages, setMessages] = useState<Message[]>([]);
  const [draft, setDraft] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const abortRef = useRef<AbortController | null>(null);
  const endRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    endRef.current?.scrollIntoView({ block: 'end' });
  }, [messages, busy]);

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
    <div className="modal-backdrop" onClick={onClose}>
      <div
        className="modal-card modal-wide ai-modal"
        role="dialog"
        aria-modal="true"
        aria-labelledby="ai-modal-title"
        onClick={(e) => e.stopPropagation()}
        onKeyDown={(e) => {
          e.stopPropagation(); // typing here never drives the arcade controls
          if (e.key === 'Escape') onClose();
        }}
        onKeyUp={(e) => e.stopPropagation()}
      >
        <div className="modal-header">
          <div className="modal-title-group">
            <Sparkles size={18} />
            <h2 id="ai-modal-title">Ask AI</h2>
            <span className="ai-model-tag mono">{model}</span>
          </div>
          <button type="button" className="btn-icon" onClick={onClose} aria-label="Close">
            <X size={18} />
          </button>
        </div>

        <div className="modal-body ai-body">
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
                            onClick={() => {
                              onUseCode(part.content);
                              onClose();
                            }}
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
          <div ref={endRef} />
        </div>

        <form
          className="ai-input-row"
          onSubmit={(e) => {
            e.preventDefault();
            void send(draft);
          }}
        >
          <textarea
            className="input-text ai-input"
            rows={2}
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
      </div>
    </div>
  );
};
