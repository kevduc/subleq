import React, { useMemo, useRef, useState } from 'react';
import { Crosshair, Check, X, MemoryStick } from 'lucide-react';
import { SubleqCPU } from '../core/cpu';
import { formatBytes, formatHexAddr } from '../core/memoryMap';

interface MemoryInspectorProps {
  cpu: SubleqCPU;
  renderTick: number;
  addressToLabels: Map<number, string[]>;
  jumpTarget: { addr: number; nonce: number } | null;
  onPokeMemory: (addr: number, val: number) => void;
}

type ViewMode = 'triples' | 'words8';

const ROW_HEIGHT = 28;
const CELL_MIN_WIDTH = 114;
const CELL_GAP = 5;
const STACKED_CELL_HEIGHT = 30;
const STACKED_ROW_HEADER_HEIGHT = 27;
const MAX_SCROLL_HEIGHT = 8_000_000;
const TOUCH_EDITOR_QUERY = '(max-width: 600px), (pointer: coarse)';

export const MemoryInspector: React.FC<MemoryInspectorProps> = ({
  cpu,
  renderTick: _renderTick,
  addressToLabels,
  jumpTarget,
  onPokeMemory,
}) => {
  const [mode, setMode] = useState<ViewMode>('triples');
  const [scrollTop, setScrollTop] = useState(0);
  const [viewport, setViewport] = useState({ width: 800, height: 600 });
  const [jumpInput, setJumpInput] = useState('');
  const [editingAddr, setEditingAddr] = useState<number | null>(null);
  const [editValue, setEditValue] = useState('');
  const [touchEditor, setTouchEditor] = useState(
    () => window.matchMedia?.(TOUCH_EDITOR_QUERY).matches ?? false,
  );
  const scrollRef = useRef<HTMLDivElement | null>(null);
  const restoreFocusAddr = useRef<number | null>(null);
  const dockEditor = touchEditor || viewport.width < 320;

  React.useEffect(() => {
    const query = window.matchMedia?.(TOUCH_EDITOR_QUERY);
    const update = () => setTouchEditor(query?.matches ?? false);
    query?.addEventListener('change', update);
    return () => query?.removeEventListener('change', update);
  }, []);

  React.useEffect(() => {
    const el = scrollRef.current;
    if (!el) return;
    const measure = () => {
      const { clientWidth: width, clientHeight: height } = el;
      if (width > 0 && height > 0) {
        setViewport((previous) => previous.width === width && previous.height === height
          ? previous
          : { width, height });
      }
    };
    measure();
    if (typeof ResizeObserver !== 'undefined') {
      const ro = new ResizeObserver(measure);
      ro.observe(el);
      return () => ro.disconnect();
    }
  }, []);

  const stepPerRow = mode === 'triples' ? 3 : 8;
  const rowContentWidth = viewport.width - 16;
  const inlineHeaderWidth = mode === 'triples' ? 118 + 96 + 12 : 118 + 6;
  const inlineCellsWidth = stepPerRow * CELL_MIN_WIDTH + (stepPerRow - 1) * CELL_GAP;
  const stacked = inlineHeaderWidth + inlineCellsWidth > rowContentWidth;
  const columns = stacked
    ? Math.min(stepPerRow, Math.max(1, Math.floor((rowContentWidth + CELL_GAP) / (CELL_MIN_WIDTH + CELL_GAP))))
    : stepPerRow;
  const rowHeight = stacked
    ? STACKED_ROW_HEADER_HEIGHT + Math.ceil(stepPerRow / columns) * (STACKED_CELL_HEIGHT + CELL_GAP)
    : ROW_HEIGHT;
  const totalRows = Math.ceil(cpu.layout.memSize / stepPerRow);
  const totalHeight = totalRows * rowHeight;
  // Large memories can exceed browser element-height limits with stacked rows.
  const scrollHeight = Math.min(totalHeight, MAX_SCROLL_HEIGHT);
  const scrollScale = totalHeight > scrollHeight
    ? (totalHeight - viewport.height) / (scrollHeight - viewport.height)
    : 1;
  const virtualTop = scrollTop * scrollScale;
  const previousLayout = useRef({ rowHeight, stepPerRow, scrollScale });

  React.useLayoutEffect(() => {
    const previous = previousLayout.current;
    if (previous.rowHeight === rowHeight && previous.stepPerRow === stepPerRow
      && previous.scrollScale === scrollScale) return;
    previousLayout.current = { rowHeight, stepPerRow, scrollScale };
    const firstAddress = Math.floor(scrollTop * previous.scrollScale / previous.rowHeight)
      * previous.stepPerRow;
    const nextScroll = Math.floor(firstAddress / stepPerRow) * rowHeight / scrollScale;
    if (scrollRef.current) {
      scrollRef.current.scrollTop = nextScroll;
      setScrollTop(scrollRef.current.scrollTop);
    }
  }, [rowHeight, stepPerRow, scrollScale, scrollTop]);

  const scrollToAddress = React.useCallback((addr: number) => {
    const clamped = Math.max(0, Math.min(cpu.layout.memSize - 1, addr));
    const rowIdx = Math.floor(clamped / stepPerRow);
    const contextRows = Math.min(3, Math.max(0, Math.floor(viewport.height / rowHeight) - 1));
    const nextScroll = Math.max(0, (rowIdx - contextRows) * rowHeight / scrollScale);
    if (scrollRef.current) {
      scrollRef.current.scrollTop = nextScroll;
    }
    setScrollTop(scrollRef.current?.scrollTop ?? nextScroll);
  }, [cpu.layout.memSize, stepPerRow, rowHeight, scrollScale, viewport.height]);

  React.useLayoutEffect(() => {
    const addr = restoreFocusAddr.current;
    const viewport = scrollRef.current;
    if (editingAddr !== null || addr === null || !viewport) return;

    const cell = viewport.querySelector<HTMLButtonElement>(`[data-memory-address="${addr}"]`);
    const cellBounds = cell?.getBoundingClientRect();
    const viewportBounds = viewport.getBoundingClientRect();
    if (!cell || !cellBounds || cellBounds.top < viewportBounds.top
      || cellBounds.bottom > viewportBounds.bottom) {
      scrollToAddress(addr);
      return;
    }
    restoreFocusAddr.current = null;
    cell.focus({ preventScroll: true });
  }, [editingAddr, scrollTop, scrollToAddress]);

  React.useEffect(() => {
    if (jumpTarget) {
      scrollToAddress(jumpTarget.addr);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [jumpTarget]);

  const handleJumpSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const q = jumpInput.trim();
    if (!q) return;

    // Check hex or decimal first
    if (/^0x[0-9a-fA-F]+$/.test(q)) {
      scrollToAddress(parseInt(q.slice(2), 16));
      return;
    }
    if (/^\d+$/.test(q)) {
      scrollToAddress(parseInt(q, 10));
      return;
    }

    // Search label name
    const lower = q.toLowerCase();
    for (const [addr, names] of addressToLabels.entries()) {
      if (names.some((n) => n.toLowerCase() === lower || n.toLowerCase().includes(lower))) {
        scrollToAddress(addr);
        return;
      }
    }
  };

  const startRow = Math.max(0, Math.floor(virtualTop / rowHeight) - 4);
  const visibleCount = Math.ceil(viewport.height / rowHeight) + 8;
  const endRow = Math.min(totalRows, startRow + visibleCount);

  const regionBadge = (addr: number) => {
    if (addr >= cpu.layout.vramBase) return 'reg-vram';
    if (addr >= cpu.layout.mmioBase) return 'reg-mmio';
    return 'reg-ram';
  };

  const startEditing = (addr: number) => {
    restoreFocusAddr.current = null;
    setEditingAddr(addr);
    setEditValue(String(cpu.mem[addr]));
  };

  const closeEdit = () => {
    restoreFocusAddr.current = editingAddr;
    setEditingAddr(null);
  };

  const commitEdit = () => {
    if (editingAddr === null) return;
    const parsed = Number(editValue.trim());
    if (Number.isFinite(parsed)) {
      onPokeMemory(editingAddr, parsed | 0);
    }
    closeEdit();
  };

  const renderEditor = (addr: number, align?: 'left' | 'right') => {
    const addressLabel = `Edit ${formatHexAddr(addr, cpu.layout.memSize)}`;
    return (
      <form
        className={`mem-edit-form${align ? ` mem-edit-form-inline align-${align}` : ''}`}
        onSubmit={(e) => {
          e.preventDefault();
          commitEdit();
        }}
        onKeyDown={(e) => {
          e.stopPropagation();
          if (e.key === 'Escape') {
            e.preventDefault();
            closeEdit();
          }
          if (e.key === 'Enter' && e.target instanceof HTMLInputElement) {
            e.preventDefault();
            commitEdit();
          }
        }}
        onKeyUp={(e) => e.stopPropagation()}
      >
        {!align && <label htmlFor="mem-edit-value" className="mono">{addressLabel}</label>}
        <input
          key={addr}
          id="mem-edit-value"
          type="text"
          className="mem-inline-input"
          aria-label={align ? addressLabel : undefined}
          value={editValue}
          autoComplete="off"
          spellCheck={false}
          autoFocus
          onChange={(e) => setEditValue(e.target.value)}
        />
        <button type="submit" className="mem-mini-btn" aria-label="Save memory value" title="Save">
          <Check size={16} />
        </button>
        <button
          type="button"
          className="mem-mini-btn"
          aria-label="Cancel memory edit"
          title="Cancel"
          onClick={closeEdit}
        >
          <X size={16} />
        </button>
      </form>
    );
  };

  const recentThreshold = useMemo(() => Math.max(1, cpu.cycles - 64), [cpu.cycles]);

  const rows: React.ReactNode[] = [];
  for (let r = startRow; r < endRow; r++) {
    const baseAddr = r * stepPerRow;
    const isPcRow = cpu.pc >= baseAddr && cpu.pc < baseAddr + stepPerRow;
    const labels = addressToLabels.get(baseAddr);

    rows.push(
      <div
        key={r}
        className={`mem-row ${stacked ? 'mem-row-stacked' : ''} ${isPcRow ? 'mem-row-pc' : ''} ${regionBadge(baseAddr)}`}
        style={{
          position: 'absolute',
          top: r * rowHeight + scrollTop - virtualTop,
          left: 0,
          right: 0,
          height: rowHeight,
        }}
      >
        <span className="mem-addr" title={`Decimal address: ${baseAddr}`}>
          {formatHexAddr(baseAddr, cpu.layout.memSize)}
          <small> ({baseAddr})</small>
        </span>

        {mode === 'triples' && (
          <span className="mem-label" title={labels?.join(', ')}>
            {labels ? `${labels[0]}:` : ''}
          </span>
        )}

        <div className="mem-cells" style={{ '--mem-cols': columns } as React.CSSProperties}>
          {Array.from({ length: stepPerRow }).map((_, offset) => {
            const addr = baseAddr + offset;
            if (addr >= cpu.layout.memSize) {
              return <span key={offset} className="mem-cell empty" />;
            }
            const val = cpu.mem[addr];
            const isPcExact = cpu.pc === addr;
            const stamp = cpu.writeCycleStamp[addr];
            const isRecent = stamp > 0 && stamp >= recentThreshold;

            if (editingAddr === addr && !dockEditor) {
              const align = (offset % columns) + 0.5 <= columns / 2 ? 'left' : 'right';
              return (
                <div key={offset} className="mem-cell-editor">
                  {renderEditor(addr, align)}
                </div>
              );
            }

            return (
              <button
                key={offset}
                type="button"
                data-memory-address={addr}
                className={`mem-cell ${isPcExact ? 'cell-pc' : ''} ${isRecent ? 'cell-mutated' : ''} ${editingAddr === addr ? 'editing' : ''}`}
                onClick={() => startEditing(addr)}
                title={`mem[${addr}] (${formatHexAddr(addr, cpu.layout.memSize)}) = ${val} — Click to edit live`}
              >
                {mode === 'triples' && (
                  <em className="op-tag">{offset === 0 ? 'A' : offset === 1 ? 'B' : 'C'}</em>
                )}
                <span className="mem-val">{val}</span>
              </button>
            );
          })}
        </div>
      </div>
    );
  }

  return (
    <div className="inspector-card">
      <div className="inspector-header">
        <div className="inspector-title">
          <MemoryStick size={14} />
          <span>
            LIVE MEMORY INSPECTOR ({formatBytes(cpu.layout.memSize)} — CLICK ANY WORD TO
            POKE)
          </span>
        </div>
        <div className="inspector-controls">
          <div className="segmented">
            <button
              type="button"
              className={mode === 'triples' ? 'active' : ''}
              onClick={() => setMode('triples')}
            >
              A, B, C Triples
            </button>
            <button
              type="button"
              className={mode === 'words8' ? 'active' : ''}
              onClick={() => setMode('words8')}
            >
              8-Word Grid
            </button>
          </div>
        </div>
      </div>

      <div className="inspector-jumpbar">
        <div className="quick-jumps">
          <button
            type="button"
            className="btn-chip"
            onClick={() => scrollToAddress(Math.max(0, cpu.pc))}
          >
            <Crosshair size={12} /> Jump PC ({cpu.pc})
          </button>
          <button type="button" className="btn-chip" onClick={() => scrollToAddress(0)}>
            0x0000
          </button>
          <button
            type="button"
            className="btn-chip"
            onClick={() => scrollToAddress(cpu.layout.mmioBase)}
          >
            MMIO ({cpu.layout.mmioBase})
          </button>
          <button
            type="button"
            className="btn-chip"
            onClick={() => scrollToAddress(cpu.layout.vramBase)}
          >
            VRAM ({cpu.layout.vramBase})
          </button>
        </div>

        <form onSubmit={handleJumpSubmit} className="jump-form">
          <input
            type="text"
            className="jump-input mono"
            placeholder="Addr, 0xHex, or label…"
            value={jumpInput}
            onChange={(e) => setJumpInput(e.target.value)}
          />
          <button type="submit" className="btn-chip">
            Go
          </button>
        </form>
      </div>

      {editingAddr !== null && dockEditor && renderEditor(editingAddr)}
      <div
        ref={scrollRef}
        className="mem-viewport"
        onScroll={(e) => setScrollTop(e.currentTarget.scrollTop)}
      >
        <div style={{
          height: scrollHeight,
          position: 'relative',
          '--mem-cell-gap': `${CELL_GAP}px`,
          '--mem-stacked-cell-height': `${STACKED_CELL_HEIGHT}px`,
        } as React.CSSProperties}>{rows}</div>
      </div>
    </div>
  );
};
