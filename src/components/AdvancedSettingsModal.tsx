import React, { useMemo, useState } from 'react';
import { X, Cpu, ShieldAlert } from 'lucide-react';
import {
  MAX_MEM_SIZE,
  MEMORY_PRESETS,
  MIN_MEM_SIZE,
  computeMemoryMap,
  formatHexAddr,
  validateMemSize,
} from '../core/memoryMap';
import { EmulatorSettings } from '../storage/programStore';

interface AdvancedSettingsModalProps {
  isOpen: boolean;
  settings: EmulatorSettings;
  activeProgramWords: number;
  onClose: () => void;
  onApply: (next: EmulatorSettings) => string | null;
}

function formatBytes(words: number): string {
  const bytes = words * 4;
  if (bytes >= 1024 * 1024) {
    return `${(bytes / (1024 * 1024)).toFixed(bytes % (1024 * 1024) === 0 ? 0 : 2)} MB`;
  }
  return `${(bytes / 1024).toFixed(bytes % 1024 === 0 ? 0 : 1)} KB`;
}

export const AdvancedSettingsModal: React.FC<AdvancedSettingsModalProps> = ({
  isOpen,
  settings,
  activeProgramWords,
  onClose,
  onApply,
}) => {
  const [memInput, setMemInput] = useState<string>(String(settings.memSize));
  const [strictMmio, setStrictMmio] = useState<boolean>(settings.strictReadOnlyMmio);
  const [watchdogInput, setWatchdogInput] = useState<string>(String(settings.watchdogCycles));
  const [applyError, setApplyError] = useState<string | null>(null);

  React.useEffect(() => {
    if (isOpen) {
      setMemInput(String(settings.memSize));
      setStrictMmio(settings.strictReadOnlyMmio);
      setWatchdogInput(String(settings.watchdogCycles));
      setApplyError(null);
    }
  }, [isOpen, settings]);

  if (!isOpen) return null;

  const parsedMem = Number(memInput.replace(/[,_\s]/g, ''));
  const memValidation = validateMemSize(parsedMem);

  const previewLayout = useMemo(() => {
    if (!memValidation.valid) return null;
    return computeMemoryMap(parsedMem);
  }, [memValidation.valid, parsedMem]);

  const parsedWatchdog = Number(watchdogInput.replace(/[,_\s]/g, ''));
  const watchdogValid =
    Number.isFinite(parsedWatchdog) && Number.isInteger(parsedWatchdog) && parsedWatchdog >= 0;

  const fitsCurrentProgram =
    previewLayout !== null && activeProgramWords <= previewLayout.programCapacity;

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!memValidation.valid) {
      setApplyError(memValidation.error ?? 'Invalid memory size.');
      return;
    }
    if (!watchdogValid) {
      setApplyError('Watchdog cycle limit must be 0 (disabled) or a positive integer.');
      return;
    }
    const err = onApply({
      ...settings,
      memSize: parsedMem,
      strictReadOnlyMmio: strictMmio,
      watchdogCycles: parsedWatchdog,
    });
    if (err) {
      setApplyError(err);
    } else {
      setApplyError(null);
      onClose();
    }
  };

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div
        className="modal-card"
        role="dialog"
        aria-modal="true"
        aria-labelledby="adv-modal-title"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="modal-header">
          <div className="modal-title-group">
            <Cpu size={18} />
            <h2 id="adv-modal-title">Advanced Hardware &amp; Memory Configuration</h2>
          </div>
          <button type="button" className="btn-icon" onClick={onClose} aria-label="Close modal">
            <X size={18} />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="modal-body">
          <div className="form-group">
            <label htmlFor="mem-size-input" className="form-label">
              Total Memory Size (32-bit signed words)
            </label>
            <div className="mem-input-row">
              <input
                id="mem-size-input"
                type="text"
                inputMode="numeric"
                className="input-text mono"
                value={memInput}
                onChange={(e) => {
                  setMemInput(e.target.value);
                  setApplyError(null);
                }}
                placeholder="e.g. 65536"
              />
              {memValidation.valid && (
                <span className="mem-bytes-badge">
                  {parsedMem.toLocaleString()} words ({formatBytes(parsedMem)})
                </span>
              )}
            </div>
            <p className="form-hint">
              Specify any exact word count between {MIN_MEM_SIZE.toLocaleString()} and{' '}
              {MAX_MEM_SIZE.toLocaleString()} words. Changing memory automatically relocates{' '}
              <code>MMIO</code> &amp; <code>VRAM</code> to the top of RAM and re-assembles the
              active program.
            </p>

            <div className="preset-chips">
              {MEMORY_PRESETS.map((p) => (
                <button
                  key={p.words}
                  type="button"
                  className={`btn-chip ${parsedMem === p.words ? 'active' : ''}`}
                  onClick={() => {
                    setMemInput(String(p.words));
                    setApplyError(null);
                  }}
                >
                  {p.label} ({p.words.toLocaleString()})
                </button>
              ))}
            </div>

            {!memValidation.valid && <p className="field-error">{memValidation.error}</p>}
            {previewLayout && !fitsCurrentProgram && (
              <p className="field-error">
                Current program uses {activeProgramWords.toLocaleString()} words, which exceeds the
                new Program RAM capacity ({previewLayout.programCapacity.toLocaleString()} words).
              </p>
            )}
          </div>

          {previewLayout && (
            <div className="mem-map-preview">
              <div className="preview-heading">Computed Memory Map Preview</div>
              <table className="mem-preview-table">
                <thead>
                  <tr>
                    <th>Region</th>
                    <th>Word Range (Dec)</th>
                    <th>Hex Range</th>
                    <th>Words</th>
                  </tr>
                </thead>
                <tbody>
                  <tr>
                    <td>Program &amp; Data RAM</td>
                    <td>
                      0 .. {previewLayout.programEnd.toLocaleString()}
                    </td>
                    <td>
                      <code>
                        {formatHexAddr(0, previewLayout.memSize)}..
                        {formatHexAddr(previewLayout.programEnd, previewLayout.memSize)}
                      </code>
                    </td>
                    <td>{previewLayout.programCapacity.toLocaleString()}</td>
                  </tr>
                  <tr>
                    <td>MMIO Registers</td>
                    <td>
                      {previewLayout.mmioBase.toLocaleString()} ..{' '}
                      {previewLayout.mmioEnd.toLocaleString()}
                    </td>
                    <td>
                      <code>
                        {formatHexAddr(previewLayout.mmioBase, previewLayout.memSize)}..
                        {formatHexAddr(previewLayout.mmioEnd, previewLayout.memSize)}
                      </code>
                    </td>
                    <td>16</td>
                  </tr>
                  <tr>
                    <td>32×32 Retro VRAM</td>
                    <td>
                      {previewLayout.vramBase.toLocaleString()} ..{' '}
                      {previewLayout.vramEnd.toLocaleString()}
                    </td>
                    <td>
                      <code>
                        {formatHexAddr(previewLayout.vramBase, previewLayout.memSize)}..
                        {formatHexAddr(previewLayout.vramEnd, previewLayout.memSize)}
                      </code>
                    </td>
                    <td>1,024</td>
                  </tr>
                </tbody>
              </table>
            </div>
          )}

          <div className="form-group">
            <label className="checkbox-row">
              <input
                type="checkbox"
                checked={strictMmio}
                onChange={(e) => setStrictMmio(e.target.checked)}
              />
              <span>
                <strong>Strict Read-Only Hardware Inputs</strong> — Raise{' '}
                <code>MEM_WRITE_READONLY</code> fault if an instruction writes to{' '}
                <code>IN_LEFT</code>..<code>IN_RANDOM</code>.
              </span>
            </label>
          </div>

          <div className="form-group">
            <label htmlFor="watchdog-input" className="form-label">
              <ShieldAlert size={14} style={{ verticalAlign: 'middle', marginRight: 6 }} />
              Runaway Loop Watchdog (0 = Disabled)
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
              placeholder="0 (disabled) or e.g. 5000000"
            />
            <p className="form-hint">
              Optional: raise a <code>CYCLE_WATCHDOG</code> fault if this many consecutive
              instructions run without hitting <code>SYNC_VBLANK</code> or <code>HALT</code>.
            </p>
          </div>

          {applyError && <div className="field-error-box">{applyError}</div>}

          <div className="modal-footer">
            <button type="button" className="btn-secondary" onClick={onClose}>
              Cancel
            </button>
            <button
              type="submit"
              className="btn-primary"
              disabled={!memValidation.valid || !watchdogValid || !fitsCurrentProgram}
            >
              Apply &amp; Re-Assemble
            </button>
          </div>
        </form>
      </div>
    </div>
  );
};
