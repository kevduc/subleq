import React, { useEffect, useMemo, useRef, useState } from 'react';
import { FolderOpen, Trash2, X, Sparkles, HardDrive, Search } from 'lucide-react';
import { ProgramEntry, ROM_CATEGORIES } from '../programs/presets';
import { resolveRomIcon } from '../core/romIcon';
import { romDescription, romTitle } from '../core/romMeta';
import { assemble } from '../core/assembler';
import { MAX_MEM_SIZE, formatBytes } from '../core/memoryMap';
import { RomIconBadge } from './RomIconBadge';

const START_HINT_SEEN = 'subleq.rom-library.start-hint-seen';

/** Program size (assembled words, null if it doesn't assemble) and line count, cached per source. */
const statsCache = new Map<string, { words: number | null; lines: number }>();
function statsFor(prog: ProgramEntry) {
  let stats = statsCache.get(prog.source);
  if (!stats) {
    const res = assemble(prog.source, MAX_MEM_SIZE);
    stats = { words: res.ok ? res.words.length : null, lines: prog.source.split(/\r?\n/).length };
    statsCache.set(prog.source, stats);
  }
  return stats;
}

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
  const haystack = `${romTitle(prog.source) || prog.name} ${prog.description} ${prog.category ?? ''}`.toLowerCase();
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
  const [showStartHint, setShowStartHint] = useState(false);
  const seenStartHint = useRef(false);
  const searchRef = useRef<HTMLInputElement | null>(null);

  useEffect(() => {
    if (!isOpen) {
      setShowStartHint(false);
      return;
    }
    setQuery('');
    const focusRequest = window.matchMedia?.('(pointer: coarse)').matches
      ? undefined
      : requestAnimationFrame(() => searchRef.current?.focus({ preventScroll: true }));

    if (!seenStartHint.current && builtInPrograms.some((prog) => prog.id === 'preset:bee-garden')) {
      seenStartHint.current = true;
      try {
        if (localStorage.getItem(START_HINT_SEEN) !== '1') {
          localStorage.setItem(START_HINT_SEEN, '1');
          setShowStartHint(true);
        }
      } catch {
        // If browser storage is unavailable, show it once for this app session.
        setShowStartHint(true);
      }
    }
    return () => {
      if (focusRequest !== undefined) cancelAnimationFrame(focusRequest);
    };
  }, [isOpen, builtInPrograms]);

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

  /** Same row for built-in and saved programs; saved ones also show when they were saved. */
  const programRow = (prog: ProgramEntry) => {
    const stats = statsFor(prog);
    const description = romDescription(prog.source) || prog.description;
    const showHint = showStartHint && prog.id === 'preset:bee-garden';
    return (
      <div
        key={prog.id}
        className={`program-row${prog.id === activeProgramId ? ' active' : ''}${showHint ? ' program-row-start' : ''}`}
      >
        <RomIconBadge icon={resolveRomIcon(prog.source, prog.id)} size={30} />
        <div className="program-info">
          <div className="program-name">
            <span>{romTitle(prog.source) || prog.name}</span>
            {showHint && <span id="bee-garden-start-hint" className="program-start-hint">Start here</span>}
          </div>
          {description && <p className="program-desc">{description}</p>}
          <p className="program-meta">
            {stats.words === null ? 'does not assemble' : `ROM ${formatBytes(stats.words)}`} ·{' '}
            {stats.lines.toLocaleString()} lines
            {!prog.builtIn && <> · saved {new Date(prog.updatedAt).toLocaleString()}</>}
          </p>
        </div>
        <div className="program-row-actions">
          <button
            type="button"
            className="btn-primary btn-sm"
            aria-describedby={showHint ? 'bee-garden-start-hint' : undefined}
            onClick={() => loadAndClose(prog)}
          >
            Load &amp; Run
          </button>
          {!prog.builtIn && (
            <button
              type="button"
              className="btn-danger-icon"
              title="Delete saved program"
              onClick={() => onDeleteSavedProgram(prog.id)}
            >
              <Trash2 size={15} />
            </button>
          )}
        </div>
      </div>
    );
  };

  const noMatches = (
    <div className="empty-saved">
      Nothing matches “{q}”.
    </div>
  );

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div
        className="modal-card modal-wide library-modal"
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
              className={`lib-tab ${!q && tab === 'builtin' ? 'active' : ''}`}
              onClick={() => {
                setTab('builtin');
                setQuery('');
                setShowStartHint(false);
              }}
            >
              <Sparkles size={14} /> Built-in ROMs ({builtInPrograms.length})
            </button>
            <button
              type="button"
              className={`lib-tab ${!q && tab === 'saved' ? 'active' : ''}`}
              onClick={() => {
                setTab('saved');
                setQuery('');
                setShowStartHint(false);
              }}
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
              onChange={(e) => {
                setQuery(e.target.value);
                setShowStartHint(false);
              }}
              aria-label="Search programs"
            />
          </label>
        </div>

        <div className="modal-body library-list">
          {/* A search looks through built-in and saved programs at once */}
          {q &&
            (builtInSections.length === 0 && savedMatches.length === 0 ? (
              noMatches
            ) : (
              <>
                {builtInSections.map((section) => (
                  <React.Fragment key={section.category}>
                    <div className="library-section-header">{section.category}</div>
                    {section.programs.map(programRow)}
                  </React.Fragment>
                ))}
                {savedMatches.length > 0 && (
                  <>
                    <div className="library-section-header">Saved</div>
                    {savedMatches.map(programRow)}
                  </>
                )}
              </>
            ))}

          {!q &&
            tab === 'builtin' &&
            builtInSections.map((section) => (
              <React.Fragment key={section.category}>
                <div className="library-section-header">{section.category}</div>
                {section.programs.map(programRow)}
              </React.Fragment>
            ))}

          {!q && tab === 'saved' && savedPrograms.length === 0 && (
            <div className="empty-saved">
              No saved programs yet. Edit any program and click <strong>Save</strong> in the top
              bar, or import a <code>.asm</code> / <code>.subleq</code> / <code>.json</code> file.
            </div>
          )}

          {!q && tab === 'saved' && savedPrograms.map(programRow)}
        </div>
      </div>
    </div>
  );
};
