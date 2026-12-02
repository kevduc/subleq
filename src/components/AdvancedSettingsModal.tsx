import React, { useEffect, useId, useMemo, useRef, useState } from 'react';
import {
  X,
  Settings,
  MemoryStick,
  ShieldCheck,
  ShieldAlert,
  Timer,
  AppWindow,
  KeyRound,
  Bot,
  Cpu,
  Sparkles,
  Map as MapIcon,
} from 'lucide-react';
import {
  MAX_MEM_SIZE,
  MEMORY_PRESETS,
  MIN_MEM_SIZE,
  BYTES_PER_WORD,
  computeMemoryMap,
  formatBytes,
  formatHexAddr,
  validateMemSize,
} from '../core/memoryMap';
import { EmulatorSettings } from '../storage/programStore';
import { DEFAULT_GEMINI_MODEL, GEMINI_KEY_URL, GeminiModel, isMediaModel, listGeminiModels } from '../ai/gemini';

interface AdvancedSettingsModalProps {
  isOpen: boolean;
  highlightAskAi: boolean;
  settings: EmulatorSettings;
  activeProgramWords: number;
  onClose: () => void;
  onApply: (next: EmulatorSettings) => string | null;
}

const WORDS_PER_KB = 1024 / BYTES_PER_WORD;

type KeyStatus =
  | { state: 'empty' }
  | { state: 'checking' }
  | { state: 'valid'; models: GeminiModel[] }
  | { state: 'invalid'; message: string };

export const AdvancedSettingsModal: React.FC<AdvancedSettingsModalProps> = ({
  isOpen,
  highlightAskAi,
  settings,
  activeProgramWords,
  onClose,
  onApply,
}) => {
  const formId = useId();
  const [ramKbInput, setRamKbInput] = useState<string>(String(settings.memSize / WORDS_PER_KB));
  const [strictMmio, setStrictMmio] = useState<boolean>(settings.strictReadOnlyMmio);
  const [zeroOnOutOfBoundsRead, setZeroOnOutOfBoundsRead] = useState(settings.zeroOnOutOfBoundsRead);
  const [watchdogInput, setWatchdogInput] = useState<string>(String(settings.watchdogCycles));
  const [keepRunningInBackground, setKeepRunningInBackground] = useState(settings.keepRunningInBackground);
  const [applyError, setApplyError] = useState<string | null>(null);
  const [aiKey, setAiKey] = useState<string>(settings.aiApiKey);
  const [aiModel, setAiModel] = useState<string>(settings.aiModel);
  const [keyStatus, setKeyStatus] = useState<KeyStatus>({ state: 'empty' });
  const askAiSectionRef = useRef<HTMLElement>(null);
  const apiKeyRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    if (!isOpen || !highlightAskAi) return;
    apiKeyRef.current?.focus({ preventScroll: true });
    askAiSectionRef.current?.scrollIntoView?.({ block: 'nearest' });
  }, [isOpen, highlightAskAi]);

  useEffect(() => {
    if (isOpen) {
      setRamKbInput(String(settings.memSize / WORDS_PER_KB));
      setStrictMmio(settings.strictReadOnlyMmio);
      setZeroOnOutOfBoundsRead(settings.zeroOnOutOfBoundsRead);
      setWatchdogInput(String(settings.watchdogCycles));
      setKeepRunningInBackground(settings.keepRunningInBackground);
      setAiKey(settings.aiApiKey);
      setAiModel(settings.aiModel);
      setApplyError(null);
    }
  }, [isOpen, settings]);

  // Check the key (and fetch the models it can use) shortly after it stops changing
  useEffect(() => {
    if (!isOpen) return;
    const key = aiKey.trim();
    if (!key) {
      setKeyStatus({ state: 'empty' });
      return;
    }
    setKeyStatus({ state: 'checking' });
    const controller = new AbortController();
    const timer = window.setTimeout(() => {
      listGeminiModels(key, controller.signal)
        .then((models) => setKeyStatus({ state: 'valid', models }))
        .catch((err: Error) => {
          if (err.name !== 'AbortError') setKeyStatus({ state: 'invalid', message: err.message });
        });
    }, 500);
    return () => {
      window.clearTimeout(timer);
      controller.abort();
    };
  }, [aiKey, isOpen]);

  const ramKb = Number(ramKbInput.replace(/[,_\s]/g, ''));
  const memWords = ramKb * WORDS_PER_KB;
  const memValidation = Number.isInteger(ramKb)
    ? validateMemSize(memWords)
    : { valid: false, error: 'Enter a whole number of KB.' };

  const previewLayout = useMemo(() => {
    if (!memValidation.valid) return null;
    return computeMemoryMap(memWords);
  }, [memValidation.valid, memWords]);

  if (!isOpen) return null;

  const parsedWatchdog = Number(watchdogInput.replace(/[,_\s]/g, ''));
  const watchdogValid =
    Number.isFinite(parsedWatchdog) && Number.isInteger(parsedWatchdog) && parsedWatchdog >= 0;

  const fitsCurrentProgram =
    memWords === settings.memSize || (previewLayout !== null && activeProgramWords <= previewLayout.programCapacity);
  const onlyAiModel = keyStatus.state === 'valid' && keyStatus.models.length === 1 ? keyStatus.models[0] : null;
  const selectedAiModel = onlyAiModel?.id ?? aiModel.trim();
  const invalidAiModel = keyStatus.state === 'valid' && isMediaModel(selectedAiModel);

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!memValidation.valid) {
      setApplyError(memValidation.error ?? 'Invalid memory size.');
      return;
    }
    if (!watchdogValid) {
      setApplyError('Watchdog limit must be 0 (off) or a positive whole number.');
      return;
    }
    if (invalidAiModel) return;
    const err = onApply({
      ...settings,
      memSize: memWords,
      strictReadOnlyMmio: strictMmio,
      zeroOnOutOfBoundsRead,
      watchdogCycles: parsedWatchdog,
      keepRunningInBackground,
      aiApiKey: aiKey.trim(),
      aiModel: selectedAiModel || DEFAULT_GEMINI_MODEL,
    });
    if (err) {
      setApplyError(err);
    } else {
      setApplyError(null);
      onClose();
    }
  };

  const region = (name: string, from: number, to: number, words: number) => (
    <tr>
      <td>{name}</td>
      <td>
        <code>
          {formatHexAddr(from, previewLayout!.memSize)}..{formatHexAddr(to, previewLayout!.memSize)}
        </code>
      </td>
      <td>{formatBytes(words)}</td>
    </tr>
  );

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div
        className="modal-card settings-modal"
        role="dialog"
        aria-modal="true"
        aria-labelledby="adv-modal-title"
        onClick={(e) => e.stopPropagation()}
        onKeyDown={(e) => e.stopPropagation()}
        onKeyUp={(e) => e.stopPropagation()}
      >
        <div className="modal-header">
          <div className="modal-title-group">
            <Settings size={18} />
            <h2 id="adv-modal-title">Settings</h2>
          </div>
          <button type="button" className="btn-icon" onClick={onClose} aria-label="Close modal">
            <X size={18} />
          </button>
        </div>

        <form id={formId} onSubmit={handleSubmit} className="modal-body">
          {/* ---------------------------------------------------------------- Memory */}
          <section className="settings-section">
            <h3 className="settings-section-title">
              <MemoryStick size={15} /> Memory
            </h3>

            <div className="form-group">
              <label htmlFor="mem-size-input" className="form-label setting-label">
                <MemoryStick size={14} /> RAM size
              </label>
              <div className="preset-chips">
                {MEMORY_PRESETS.map((p) => (
                  <button
                    key={p.words}
                    type="button"
                    className={`btn-chip ${memWords === p.words ? 'active' : ''}`}
                    onClick={() => {
                      setRamKbInput(String(p.words / WORDS_PER_KB));
                      setApplyError(null);
                    }}
                  >
                    {p.label}
                  </button>
                ))}
              </div>
              <div className="mem-input-row">
                <input
                  id="mem-size-input"
                  type="text"
                  inputMode="numeric"
                  className="input-text mono"
                  value={ramKbInput}
                  onChange={(e) => {
                    setRamKbInput(e.target.value);
                    setApplyError(null);
                  }}
                  placeholder="e.g. 256"
                />
                <span className="input-unit">KB</span>
                {memValidation.valid && <span className="mem-bytes-badge">{formatBytes(memWords)}</span>}
              </div>
              <p className="form-hint">
                Between {formatBytes(MIN_MEM_SIZE)} and {formatBytes(MAX_MEM_SIZE)}. Memory is made of
                4-byte words; the inputs, sound chip and screen sit at the top, so changing the size
                moves them and re-assembles the program.
              </p>
              {!memValidation.valid && <p className="field-error">{memValidation.error}</p>}
              {previewLayout && !fitsCurrentProgram && (
                <p className="field-error">
                  The current program ({formatBytes(activeProgramWords)}) is larger than the space for
                  programs at this size ({formatBytes(previewLayout.programCapacity)}).
                </p>
              )}
            </div>

            {previewLayout && (
              <div className="form-group">
                <div className="form-label setting-label">
                  <MapIcon size={14} /> Memory map
                </div>
                <div className="mem-map-preview">
                  <table className="mem-preview-table">
                    <thead>
                      <tr>
                        <th>Region</th>
                        <th>Addresses</th>
                        <th>Size</th>
                      </tr>
                    </thead>
                    <tbody>
                      {region('Program & data', 0, previewLayout.programEnd, previewLayout.programCapacity)}
                      {region('Inputs, sound & sync', previewLayout.mmioBase, previewLayout.mmioEnd, 16)}
                      {region('Screen (32×32)', previewLayout.vramBase, previewLayout.vramEnd, 1024)}
                    </tbody>
                  </table>
                </div>
              </div>
            )}
          </section>

          {/* ---------------------------------------------------------------- CPU */}
          <section className="settings-section">
            <h3 className="settings-section-title">
              <Cpu size={15} /> CPU
            </h3>
            <div className="form-group">
              <label className="checkbox-row">
                <input
                  type="checkbox"
                  checked={keepRunningInBackground}
                  onChange={(e) => setKeepRunningInBackground(e.target.checked)}
                />
                <span className="setting-label">
                  <AppWindow size={14} /> <strong>Keep running in background</strong>
                </span>
              </label>
              <p className="form-hint">Continue running the ROM when the tab loses focus.</p>
            </div>
            <div className="form-group">
              <label className="checkbox-row">
                <input
                  type="checkbox"
                  checked={strictMmio}
                  onChange={(e) => setStrictMmio(e.target.checked)}
                />
                <span className="setting-label">
                  <ShieldCheck size={14} /> <strong>Read-only inputs</strong>
                </span>
              </label>
              <p className="form-hint">
                Writing to <code>IN_LEFT</code>..<code>IN_DOWN</code> raises a{' '}
                <code>MEM_WRITE_READONLY</code> fault.
              </p>
            </div>

            <div className="form-group">
              <label className="checkbox-row">
                <input
                  type="checkbox"
                  checked={zeroOnOutOfBoundsRead}
                  onChange={(e) => setZeroOnOutOfBoundsRead(e.target.checked)}
                />
                <span className="setting-label">
                  <ShieldAlert size={14} /> <strong>Return zero for out-of-bounds reads</strong>
                </span>
              </label>
              <p className="form-hint">
                By default, an invalid operand A raises <code>MEM_READ_OOB</code>. Turn this on to read zero.
              </p>
            </div>

            <div className="form-group">
              <label htmlFor="watchdog-input" className="form-label setting-label">
                <Timer size={14} /> Runaway-loop watchdog
              </label>
              <input
                id="watchdog-input"
                type="text"
                inputMode="numeric"
                className="input-text mono"
                value={watchdogInput}
                onChange={(e) => {
                  setWatchdogInput(e.target.value);
                  setApplyError(null);
                }}
                placeholder="0 (off) or e.g. 5000000"
              />
              <p className="form-hint">
                Raise a <code>CYCLE_WATCHDOG</code> fault after this many instructions without a frame
                sync or halt. 0 turns it off.
              </p>
            </div>
          </section>

          {/* ---------------------------------------------------------------- Ask AI */}
          <section
            ref={askAiSectionRef}
            className={`settings-section${highlightAskAi ? ' settings-section-highlight' : ''}`}
            aria-labelledby="ask-ai-settings-heading"
          >
            <h3 id="ask-ai-settings-heading" className="settings-section-title">
              <Sparkles size={15} /> Ask AI
            </h3>
            <div className="form-group">
              <label htmlFor="ai-key-input" className="form-label setting-label">
                <KeyRound size={14} /> Gemini API key
              </label>
              <input
                id="ai-key-input"
                ref={apiKeyRef}
                type="text"
                autoComplete="off"
                autoCapitalize="none"
                spellCheck={false}
                className="input-text mono api-key-input"
                value={aiKey}
                onChange={(e) => setAiKey(e.target.value)}
                placeholder="Paste your key"
              />
              <p className="form-hint">
                Get a free key at{' '}
                <a href={GEMINI_KEY_URL} target="_blank" rel="noreferrer">
                  aistudio.google.com/apikey
                </a>
                . It is stored only in this browser and sent only to Google's Gemini API.
              </p>
              {keyStatus.state === 'checking' && <p className="form-hint">Checking the key…</p>}
              {keyStatus.state === 'invalid' && <p className="field-error">{keyStatus.message}</p>}
            </div>

            {keyStatus.state === 'valid' && (
              <div className="form-group">
                <label htmlFor="ai-model-input" className="form-label setting-label">
                  <Bot size={14} /> Model
                </label>
                <input
                  id="ai-model-input"
                  type="text"
                  list={onlyAiModel ? undefined : 'ai-model-options'}
                  className="input-text mono"
                  value={onlyAiModel?.id ?? aiModel}
                  readOnly={Boolean(onlyAiModel)}
                  onChange={onlyAiModel ? undefined : (e) => setAiModel(e.target.value)}
                  placeholder={DEFAULT_GEMINI_MODEL}
                  aria-invalid={invalidAiModel || undefined}
                />
                {!onlyAiModel && (
                  <>
                    <datalist id="ai-model-options">
                      {keyStatus.models.map((m) => (
                        <option key={m.id} value={m.id}>
                          {m.displayName}
                        </option>
                      ))}
                    </datalist>
                    <p className="form-hint">
                      Pick a text model available to your key, or type its model ID.
                      {invalidAiModel && <span className="field-error"> Choose a text chat model.</span>}
                      {!invalidAiModel && selectedAiModel && !keyStatus.models.some((m) => m.id === selectedAiModel) && (
                        <span className="field-warning"> “{selectedAiModel}” is not in that list.</span>
                      )}
                    </p>
                  </>
                )}
              </div>
            )}
          </section>
        </form>

        <div className="modal-footer">
          {applyError && <div className="field-error-box" role="alert">{applyError}</div>}
          <button type="button" className="btn-secondary" onClick={onClose}>
            Cancel
          </button>
          <button
            type="submit"
            form={formId}
            className="btn-primary"
            disabled={!memValidation.valid || !watchdogValid || !fitsCurrentProgram || invalidAiModel}
          >
            Apply
          </button>
        </div>
      </div>
    </div>
  );
};
