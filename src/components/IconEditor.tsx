import React, { useEffect, useRef, useState } from 'react';
import { Dices } from 'lucide-react';
import { RETRO_PALETTE } from '../core/palette';
import { generateRandomRomIcon, normalizeIconCode } from '../core/romIcon';

interface IconEditorProps {
  icon: string;
  onApply: (icon: string) => void;
  onClose: () => void;
}

/** Popup to paint the 3x3 ROM icon: pick a palette color, click cells to fill them. */
export const IconEditor: React.FC<IconEditorProps> = ({ icon, onApply, onClose }) => {
  const [cells, setCells] = useState<string[]>(() => (normalizeIconCode(icon) ?? '000000000').split(''));
  const [brush, setBrush] = useState<string>(() => cells.find((c) => c !== '0') ?? 'A');
  const ref = useRef<HTMLDivElement | null>(null);

  // The editor stays open (keeping the draft) until Apply or Cancel; Escape cancels
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    document.addEventListener('keydown', onKey);
    return () => document.removeEventListener('keydown', onKey);
  }, [onClose]);

  const paint = (i: number) => setCells((prev) => prev.map((c, j) => (j === i ? brush : c)));

  return (
    <div
      ref={ref}
      className="icon-editor"
      role="dialog"
      aria-label="Edit ROM icon"
      onKeyDown={(e) => e.stopPropagation()}
      onKeyUp={(e) => e.stopPropagation()}
    >
      <div className="icon-editor-grid">
        {cells.map((c, i) => (
          <button
            key={i}
            type="button"
            className="icon-editor-cell"
            style={{ backgroundColor: RETRO_PALETTE[parseInt(c, 16)].hex }}
            onClick={() => paint(i)}
            aria-label={`Cell ${i + 1}: color ${c}`}
          />
        ))}
      </div>
      <div className="icon-editor-palette" role="radiogroup" aria-label="Color">
        {RETRO_PALETTE.map((p) => {
          const hex = p.index.toString(16).toUpperCase();
          return (
            <button
              key={p.index}
              type="button"
              role="radio"
              aria-checked={brush === hex}
              className={`icon-editor-swatch ${brush === hex ? 'active' : ''}`}
              style={{ backgroundColor: p.hex }}
              title={`${hex}: ${p.name}`}
              onClick={() => setBrush(hex)}
            />
          );
        })}
      </div>
      <div className="icon-editor-actions">
        <button
          type="button"
          className="btn-secondary btn-sm icon-only"
          onClick={() => setCells(generateRandomRomIcon().split(''))}
          title="Random icon"
          aria-label="Random icon"
        >
          <Dices size={14} />
        </button>
        <span className="icon-editor-spacer" />
        <button type="button" className="btn-secondary btn-sm" onClick={onClose}>
          Cancel
        </button>
        <button
          type="button"
          className="btn-primary btn-sm"
          onClick={() => {
            onApply(cells.join(''));
            onClose();
          }}
        >
          Apply
        </button>
      </div>
    </div>
  );
};
