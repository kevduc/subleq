import React, { useState } from 'react';
import { FolderOpen, Trash2, X, Sparkles, HardDrive } from 'lucide-react';
import { ProgramEntry } from '../programs/presets';
import { resolveRomIcon } from '../core/romIcon';
import { RomIconBadge } from './RomIconBadge';

interface ProgramLibraryModalProps {
  isOpen: boolean;
  builtInPrograms: readonly ProgramEntry[];
  savedPrograms: ProgramEntry[];
  activeProgramId: string;
  onClose: () => void;
  onSelectProgram: (program: ProgramEntry) => void;
  onDeleteSavedProgram: (id: string) => void;
}

export const ProgramLibraryModal: React.FC<ProgramLibraryModalProps> = ({
  isOpen,
  builtInPrograms,
  savedPrograms,
  activeProgramId,
  onClose,
  onSelectProgram,
  onDeleteSavedProgram,
}) => {
  const [tab, setTab] = useState<'builtin' | 'saved'>('builtin');

  if (!isOpen) return null;

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div
        className="modal-card modal-wide"
        role="dialog"
        aria-modal="true"
        aria-labelledby="lib-modal-title"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="modal-header">
          <div className="modal-title-group">
            <FolderOpen size={18} />
            <h2 id="lib-modal-title">Load SUBLEQ Program</h2>
          </div>
          <button type="button" className="btn-icon" onClick={onClose} aria-label="Close modal">
            <X size={18} />
          </button>
        </div>

        <div className="library-tabs">
          <button
            type="button"
            className={`lib-tab ${tab === 'builtin' ? 'active' : ''}`}
            onClick={() => setTab('builtin')}
          >
            <Sparkles size={14} /> Built-in ROMs ({builtInPrograms.length})
          </button>
          <button
            type="button"
            className={`lib-tab ${tab === 'saved' ? 'active' : ''}`}
            onClick={() => setTab('saved')}
          >
            <HardDrive size={14} /> Locally Saved ({savedPrograms.length})
          </button>
        </div>

        <div className="modal-body library-list">
          {tab === 'builtin' &&
            builtInPrograms.map((prog) => (
              <div
                key={prog.id}
                className={`program-row ${prog.id === activeProgramId ? 'active' : ''}`}
              >
                <RomIconBadge icon={resolveRomIcon(prog.source, prog.id)} size={30} />
                <div className="program-info">
                  <div className="program-name">
                    {prog.name}
                    {prog.id === 'preset:breakout' && <span className="rom-badge">DEFAULT</span>}
                  </div>
                  <p className="program-desc">{prog.description}</p>
                </div>
                <button
                  type="button"
                  className="btn-primary btn-sm"
                  onClick={() => {
                    onSelectProgram(prog);
                    onClose();
                  }}
                >
                  Load &amp; Run
                </button>
              </div>
            ))}

          {tab === 'saved' && savedPrograms.length === 0 && (
            <div className="empty-saved">
              No locally saved programs yet. Edit any instructions and click <strong>Save</strong>{' '}
              in the top bar (or import a <code>.asm</code> / <code>.subleq</code> /{' '}
              <code>.json</code> file) to store programs in IndexedDB!
            </div>
          )}

          {tab === 'saved' &&
            savedPrograms.map((prog) => (
              <div
                key={prog.id}
                className={`program-row ${prog.id === activeProgramId ? 'active' : ''}`}
              >
                <RomIconBadge icon={resolveRomIcon(prog.source, prog.id)} size={30} />
                <div className="program-info">
                  <div className="program-name">
                    {prog.name}
                    {prog.preferredMemSize && (
                      <span className="rom-badge">
                        {prog.preferredMemSize.toLocaleString()} words
                      </span>
                    )}
                  </div>
                  <p className="program-desc">
                    Saved {new Date(prog.updatedAt).toLocaleString()} ·{' '}
                    {prog.source.split(/\r?\n/).length} lines
                  </p>
                </div>
                <div className="program-row-actions">
                  <button
                    type="button"
                    className="btn-primary btn-sm"
                    onClick={() => {
                      onSelectProgram(prog);
                      onClose();
                    }}
                  >
                    Load &amp; Run
                  </button>
                  <button
                    type="button"
                    className="btn-danger-icon"
                    title="Delete saved program"
                    onClick={() => onDeleteSavedProgram(prog.id)}
                  >
                    <Trash2 size={15} />
                  </button>
                </div>
              </div>
            ))}
        </div>
      </div>
    </div>
  );
};
