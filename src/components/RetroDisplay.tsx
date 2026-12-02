import React, { useEffect, useRef, useState } from 'react';
import { Check, ChevronDown, Eye, EyeOff, Maximize2, Minimize2, Volume2, VolumeX } from 'lucide-react';
import { InputState, SubleqCPU } from '../core/cpu';
import { ClockSpeedId } from '../storage/programStore';

/** CPU clock choices, shown inside the monitor's status pill. */
const CLOCK_GROUPS: Array<{ heading: string; options: Array<{ id: ClockSpeedId; label: string }> }> = [
  {
    heading: 'Instructions per second',
    options: [
      { id: '1hz', label: '1 Hz' },
      { id: '10hz', label: '10 Hz' },
      { id: '250hz', label: '250 Hz' },
      { id: '5khz', label: '5 kHz' },
    ],
  },
  {
    heading: 'Frames per second',
    options: [
      { id: 'vblank60', label: '60 fps' },
      { id: 'turbo', label: '240 fps' }, // 4 frames per screen refresh
    ],
  },
];
import { DISPLAY_HEIGHT, DISPLAY_WIDTH, formatHexAddr } from '../core/memoryMap';
import { RETRO_PALETTE } from '../core/palette';

interface RetroDisplayProps {
  cpu: SubleqCPU;
  clockRunning: boolean;
  renderTick: number;
  showPixelGrid: boolean;
  onToggleGrid: () => void;
  soundMuted: boolean;
  onToggleSound: () => void;
  clockSpeed: ClockSpeedId;
  onClockChange: (speed: ClockSpeedId) => void;
  onInputChange: (patch: Partial<InputState>) => void;
}

const CELL_PX = 16;
const CANVAS_W = DISPLAY_WIDTH * CELL_PX; // 512
const CANVAS_H = DISPLAY_HEIGHT * CELL_PX; // 512

export const RetroDisplay: React.FC<RetroDisplayProps> = ({
  cpu,
  clockRunning,
  renderTick,
  showPixelGrid,
  onToggleGrid,
  soundMuted,
  onToggleSound,
  clockSpeed,
  onClockChange,
  onInputChange,
}) => {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const cardRef = useRef<HTMLDivElement | null>(null);
  const [isFullscreen, setIsFullscreen] = useState(false);
  const [clockOpen, setClockOpen] = useState(false);
  const clockRef = useRef<HTMLDivElement>(null);
  const clockButtonRef = useRef<HTMLButtonElement>(null);
  const clockLabel = CLOCK_GROUPS.flatMap((group) => group.options).find((opt) => opt.id === clockSpeed)?.label;

  useEffect(() => {
    if (!clockOpen) return;
    const closeOutside = (event: PointerEvent) => {
      if (!clockRef.current?.contains(event.target as Node)) setClockOpen(false);
    };
    document.addEventListener('pointerdown', closeOutside);
    return () => document.removeEventListener('pointerdown', closeOutside);
  }, [clockOpen]);

  useEffect(() => {
    const onChange = () => setIsFullscreen(document.fullscreenElement === cardRef.current);
    document.addEventListener('fullscreenchange', onChange);
    return () => document.removeEventListener('fullscreenchange', onChange);
  }, []);

  const toggleFullscreen = () => {
    if (document.fullscreenElement) {
      void document.exitFullscreen();
    } else {
      void cardRef.current?.requestFullscreen?.().catch(() => {});
    }
  };
  const [hoverCell, setHoverCell] = useState<{
    x: number;
    y: number;
    addr: number;
    rawVal: number;
    colorIdx: number;
  } | null>(null);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    const vramBase = cpu.layout.vramBase;
    const mem = cpu.mem;

    for (let y = 0; y < DISPLAY_HEIGHT; y++) {
      const rowOffset = vramBase + y * DISPLAY_WIDTH;
      const py = y * CELL_PX;
      for (let x = 0; x < DISPLAY_WIDTH; x++) {
        const raw = mem[rowOffset + x];
        const colorIdx = raw & 0xf;
        ctx.fillStyle = RETRO_PALETTE[colorIdx].hex;
        ctx.fillRect(x * CELL_PX, py, CELL_PX, CELL_PX);
      }
    }

    if (showPixelGrid) {
      ctx.strokeStyle = 'rgba(0, 0, 0, 0.28)';
      ctx.lineWidth = 1;
      ctx.beginPath();
      for (let i = 1; i < DISPLAY_WIDTH; i++) {
        const p = i * CELL_PX + 0.5;
        ctx.moveTo(p, 0);
        ctx.lineTo(p, CANVAS_H);
        ctx.moveTo(0, p);
        ctx.lineTo(CANVAS_W, p);
      }
      ctx.stroke();
    }
  }, [cpu, renderTick, showPixelGrid]);

  const handleMouseMove = (e: React.MouseEvent<HTMLCanvasElement>) => {
    const rect = e.currentTarget.getBoundingClientRect();
    const scaleX = DISPLAY_WIDTH / rect.width;
    const scaleY = DISPLAY_HEIGHT / rect.height;
    const x = Math.floor((e.clientX - rect.left) * scaleX);
    const y = Math.floor((e.clientY - rect.top) * scaleY);
    if (x >= 0 && x < DISPLAY_WIDTH && y >= 0 && y < DISPLAY_HEIGHT) {
      const addr = cpu.layout.vramBase + y * DISPLAY_WIDTH + x;
      const rawVal = cpu.mem[addr];
      setHoverCell({ x, y, addr, rawVal, colorIdx: rawVal & 0xf });
    } else {
      setHoverCell(null);
    }
  };

  const inputs = cpu.getInputs();

  const padButton = (
    key: keyof InputState,
    className: string,
    label: React.ReactNode,
    keys: string[]
  ) => (
    <button
      type="button"
      className={`pad-btn ${className} ${inputs[key] ? 'pressed' : ''}`}
      onPointerDown={() => onInputChange({ [key]: true })}
      onPointerUp={() => onInputChange({ [key]: false })}
      onPointerLeave={() => onInputChange({ [key]: false })}
      onPointerCancel={() => onInputChange({ [key]: false })}
      title={`${String(key).toUpperCase()} (${keys.join(' / ')})`}
    >
      <span className="pad-label">{label}</span>
      <span className="pad-keys">
        {keys.map((k, i) => (
          <React.Fragment key={k}>
            {i > 0 && ' / '}
            <kbd>{k}</kbd>
          </React.Fragment>
        ))}
      </span>
    </button>
  );

  return (
    <div className="display-card" ref={cardRef}>
      <div className="display-header">
        <div className="display-title-group">
          <span className="crt-dot" />
          <span className="panel-heading panel-heading-stacked">
            VRAM MONITOR
            <span className="panel-subheading">32×32 (16-COLOR)</span>
          </span>
        </div>
        <div className="display-meta">
          <button
            type="button"
            className={`btn-chip ${showPixelGrid ? 'active' : ''}`}
            onClick={onToggleGrid}
            title={showPixelGrid ? "Hide pixel grid overlay" : "Show pixel grid overlay"}
            aria-pressed={showPixelGrid}
          >
            {showPixelGrid ? <Eye size={13} /> : <EyeOff size={13} />} Grid
          </button>
          <button
            type="button"
            className="btn-icon"
            onClick={onToggleSound}
            title={soundMuted ? 'Unmute sound' : 'Mute sound'}
            aria-label={soundMuted ? 'Unmute sound' : 'Mute sound'}
            aria-pressed={!soundMuted}
          >
            {soundMuted ? <VolumeX size={16} /> : <Volume2 size={16} />}
          </button>
          {/* Clock picker; the dot is green while the CPU runs */}
          <div
            ref={clockRef}
            className="dropdown-wrap"
            onBlur={(event) => {
              if (!event.currentTarget.contains(event.relatedTarget)) setClockOpen(false);
            }}
            onKeyDown={(event) => {
              event.stopPropagation();
              if (event.key === 'Escape' && clockOpen) {
                setClockOpen(false);
                clockButtonRef.current?.focus();
              }
            }}
          >
            <button
              ref={clockButtonRef}
              type="button"
              className={`status-badge status-clock ${clockRunning ? 'clock-running' : 'clock-idle'}`}
              aria-label={`CPU clock speed: ${clockLabel}`}
              aria-expanded={clockOpen}
              onClick={() => setClockOpen((open) => !open)}
            >
              <span className="clock-dot" aria-hidden="true" />
              {clockLabel}
              <ChevronDown size={12} aria-hidden="true" />
            </button>
            {clockOpen && (
              <div className="dropdown-menu clock-menu">
                {CLOCK_GROUPS.map(({ heading, options }) => (
                  <div key={heading} role="group" aria-label={heading}>
                    <div className="clock-group-heading" aria-hidden="true">{heading}</div>
                    {options.map(({ id, label }) => (
                      <button
                        key={id}
                        type="button"
                        aria-pressed={clockSpeed === id}
                        onClick={() => {
                          onClockChange(id);
                          setClockOpen(false);
                          clockButtonRef.current?.focus();
                        }}
                      >
                        {label}
                        {clockSpeed === id && <Check size={13} aria-hidden="true" />}
                      </button>
                    ))}
                  </div>
                ))}
              </div>
            )}
          </div>
          <button
            type="button"
            className="btn-icon"
            onClick={toggleFullscreen}
            title={isFullscreen ? 'Exit fullscreen (Esc)' : 'Fullscreen monitor (or double-click the screen)'}
            aria-label={isFullscreen ? 'Exit fullscreen' : 'Fullscreen monitor'}
          >
            {isFullscreen ? <Minimize2 size={16} /> : <Maximize2 size={16} />}
          </button>
        </div>
      </div>

      <div className="crt-bezel">
        <canvas
          ref={canvasRef}
          width={CANVAS_W}
          height={CANVAS_H}
          className="retro-canvas"
          onMouseMove={handleMouseMove}
          onMouseLeave={() => setHoverCell(null)}
          onDoubleClick={toggleFullscreen}
        />
        {cpu.status === 'FAULT' && (
          <div className="canvas-fault-overlay">
            <span>HARDWARE FAULT: {cpu.fault?.code}</span>
          </div>
        )}
      </div>

      <div className="display-telemetry">
        {hoverCell ? (
          <span>
            Pixel ({hoverCell.x}, {hoverCell.y}) · VRAM{' '}
            <code>{formatHexAddr(hoverCell.addr, cpu.layout.memSize)}</code> ({hoverCell.addr}) ={' '}
            <strong>{hoverCell.rawVal}</strong> · Color {hoverCell.colorIdx.toString(16).toUpperCase()} (
            {RETRO_PALETTE[hoverCell.colorIdx].name})
          </span>
        ) : (
          <span>
            VRAM <code>{formatHexAddr(cpu.layout.vramBase, cpu.layout.memSize)}</code>..
            <code>{formatHexAddr(cpu.layout.vramEnd, cpu.layout.memSize)}</code> · Hover pixels to
            inspect
          </span>
        )}
      </div>

      <div className="arcade-pad" aria-label="Arcade Input Controls">
        <div className="dpad" role="group" aria-label="Direction pad">
          {padButton('up', 'dpad-up', <>▲</>, ['W', '↑'])}
          {padButton('left', 'dpad-left', <>◀</>, ['A', '←'])}
          {padButton('right', 'dpad-right', <>▶</>, ['D', '→'])}
          {padButton('down', 'dpad-down', <>▼</>, ['S', '↓'])}
        </div>
        {padButton('action', 'pad-action', <>ACTION</>, ['Space'])}
      </div>

      <div className="palette-strip" title="16-Color Retro Hardware Palette (0..15)">
        {RETRO_PALETTE.map((entry) => (
          <div
            key={entry.index}
            className="palette-swatch"
            style={{ backgroundColor: entry.hex }}
            title={`Color ${entry.index}: ${entry.name} (${entry.hex})`}
          >
            <span>{entry.index.toString(16).toUpperCase()}</span>
          </div>
        ))}
      </div>
    </div>
  );
};
