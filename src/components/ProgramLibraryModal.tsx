import React, { useEffect, useMemo, useRef, useState } from 'react';
import { FolderOpen, Trash2, X, Sparkles, HardDrive, Search } from 'lucide-react';
import { ProgramEntry, ROM_CATEGORIES } from '../programs/presets';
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

const matchesQuery = (prog: ProgramEntry, query: string) => {
  if (!query) return true;
  const haystack = `${prog.name} ${prog.description} ${prog.category ?? ''}`.toLowerCase();
  return query
    .toLowerCase()
    .split(/\s+/)
    .every((word) => haystack.includes(word));
};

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
  const [query, setQuery] = useState('');
  const searchRef = useRef<HTMLInputElement | null>(null);

  useEffect(() => {
    if (isOpen) {
      setQuery('');
      requestAnimationFrame(() => searchRef.current?.focus());
    }
  }, [isOpen]);

  const q = query.trim();
  const builtInSections = useMemo(
    () =>
      ROM_CATEGORIES.map((category) => ({
        category,
        programs: builtInPrograms.filter((p) => (p.category ?? 'Demos') === category && matchesQuery(p, q)),
      })).filter((section) => section.programs.length > 0),
    [builtInPrograms, q]
  );
  const savedMatches = useMemo(() => savedPrograms.filter((p) => matchesQuery(p, q)), [savedPrograms, q]);

  if (!isOpen) return null;

  const loadAndClose = (prog: ProgramEntry) => {
    onSelectProgram(prog);
    onClose();
  };

  const builtInRow = (prog: ProgramEntry) => (
    <div key={prog.id} className={`program-row ${prog.id === activeProgramId ? 'active' : ''}`}>
      <RomIconBadge icon={resolveRomIcon(prog.source, prog.id)} size={30} />
      <div className="program-info">
        <div className="program-name">{prog.name}</div>
        <p className="program-desc">{prog.description}</p>
      </div>
      <button type="button" className="btn-primary btn-sm" onClick={() => loadAndClose(prog)}>
        Load &amp; Run
      </button>
    </div>
  );

  const noMatches = (
    <div className="empty-saved">
      Nothing matches “{q}”.
    </div>
  );

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div
        className="modal-card modal-wide"
        role="dialog"
        aria-modal="true"
        aria-labelledby="lib-modal-title"
        onClick={(e) => e.stopPropagation()}
        onKeyDown={(e) => {
          if (e.key === 'Escape') onClose();
        }}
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

        <div className="library-toolbar">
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
              <HardDrive size={14} /> Saved ({savedPrograms.length})
            </button>
          </div>
          <label className="library-search">
            <Search size={14} aria-hidden="true" />
            <input
              ref={searchRef}
              type="search"
              placeholder="Search programs…"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              aria-label="Search programs"
            />
          </label>
        </div>

        <div className="modal-body library-list">
          {tab === 'builtin' &&
            (builtInSections.length === 0
              ? noMatches
              : builtInSections.map((section) => (
                  <React.Fragment key={section.category}>
                    <div className="library-section-header">{section.category}</div>
                    {section.programs.map(builtInRow)}
                  </React.Fragment>
                )))}

          {tab === 'saved' && savedPrograms.length === 0 && (
            <div className="empty-saved">
              No saved programs yet. Edit any program and click <strong>Save</strong> in the top
              bar, or import a <code>.asm</code> / <code>.subleq</code> / <code>.json</code> file.
            </div>
          )}

          {tab === 'saved' && savedPrograms.length > 0 && savedMatches.length === 0 && noMatches}

          {tab === 'saved' &&
            savedMatches.map((prog) => (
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
                  <button type="button" className="btn-primary btn-sm" onClick={() => loadAndClose(prog)}>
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
