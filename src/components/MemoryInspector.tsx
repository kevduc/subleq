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
const DEFAULT_VIEWPORT_HEIGHT = 600;

export const MemoryInspector: React.FC<MemoryInspectorProps> = ({
  cpu,
  renderTick: _renderTick,
  addressToLabels,
  jumpTarget,
  onPokeMemory,
}) => {
  const [mode, setMode] = useState<ViewMode>('triples');
  const [scrollTop, setScrollTop] = useState(0);
  const [viewportHeight, setViewportHeight] = useState(DEFAULT_VIEWPORT_HEIGHT);
  const [jumpInput, setJumpInput] = useState('');
  const [editingAddr, setEditingAddr] = useState<number | null>(null);
  const [editValue, setEditValue] = useState('');
  const scrollRef = useRef<HTMLDivElement | null>(null);

  React.useEffect(() => {
    const el = scrollRef.current;
    if (!el) return;
    const measure = () => {
      if (el.clientHeight > 0) {
        setViewportHeight(el.clientHeight);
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
  const totalRows = Math.ceil(cpu.layout.memSize / stepPerRow);
  const totalHeight = totalRows * ROW_HEIGHT;

  const scrollToAddress = (addr: number) => {
    const clamped = Math.max(0, Math.min(cpu.layout.memSize - 1, addr));
    const rowIdx = Math.floor(clamped / stepPerRow);
    const nextScroll = Math.max(0, rowIdx * ROW_HEIGHT - ROW_HEIGHT * 3);
    if (scrollRef.current) {
      scrollRef.current.scrollTop = nextScroll;
    }
    setScrollTop(nextScroll);
  };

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

  const startRow = Math.max(0, Math.floor(scrollTop / ROW_HEIGHT) - 4);
  const visibleCount = Math.ceil(viewportHeight / ROW_HEIGHT) + 8;
  const endRow = Math.min(totalRows, startRow + visibleCount);

  const regionBadge = (addr: number) => {
    if (addr >= cpu.layout.vramBase) return 'reg-vram';
    if (addr >= cpu.layout.mmioBase) return 'reg-mmio';
    return 'reg-ram';
  };

  const startEditing = (addr: number) => {
    setEditingAddr(addr);
    setEditValue(String(cpu.mem[addr]));
  };

  const commitEdit = () => {
    if (editingAddr === null) return;
    const parsed = Number(editValue.trim());
    if (Number.isFinite(parsed)) {
      onPokeMemory(editingAddr, parsed | 0);
    }
    setEditingAddr(null);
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
        className={`mem-row ${isPcRow ? 'mem-row-pc' : ''} ${regionBadge(baseAddr)}`}
        style={{
          position: 'absolute',
          top: r * ROW_HEIGHT,
          left: 0,
          right: 0,
          height: ROW_HEIGHT,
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

        <div className="mem-cells" style={{ '--mem-cols': stepPerRow } as React.CSSProperties}>
          {Array.from({ length: stepPerRow }).map((_, offset) => {
            const addr = baseAddr + offset;
            if (addr >= cpu.layout.memSize) {
              return <span key={offset} className="mem-cell empty" />;
            }
            const val = cpu.mem[addr];
            const isPcExact = cpu.pc === addr;
            const stamp = cpu.writeCycleStamp[addr];
            const isRecent = stamp > 0 && stamp >= recentThreshold;

            return (
              <button
                key={offset}
                type="button"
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

      {editingAddr !== null && (
        <form
          className="mem-edit-form"
          onSubmit={(e) => {
            e.preventDefault();
            commitEdit();
          }}
          onKeyDown={(e) => {
            e.stopPropagation();
            if (e.key === 'Escape') {
              e.preventDefault();
              setEditingAddr(null);
            }
            if (e.key === 'Enter' && e.target instanceof HTMLInputElement) {
              e.preventDefault();
              commitEdit();
            }
          }}
          onKeyUp={(e) => e.stopPropagation()}
        >
          <label htmlFor="mem-edit-value" className="mono">
            Edit {formatHexAddr(editingAddr, cpu.layout.memSize)}
          </label>
          <input
            key={editingAddr}
            id="mem-edit-value"
            type="text"
            className="mem-inline-input"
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
            onClick={() => setEditingAddr(null)}
          >
            <X size={16} />
          </button>
        </form>
      )}
      <div
        ref={scrollRef}
        className="mem-viewport"
        onScroll={(e) => setScrollTop(e.currentTarget.scrollTop)}
      >
        <div style={{ height: totalHeight, position: 'relative' }}>{rows}</div>
      </div>
    </div>
  );
};
