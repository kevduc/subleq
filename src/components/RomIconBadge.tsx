import React from 'react';
import { RETRO_PALETTE } from '../core/palette';
import { normalizeIconCode } from '../core/romIcon';

interface RomIconBadgeProps {
  icon: string;
  size?: number;
  onClick?: () => void;
  title?: string;
}

export const RomIconBadge: React.FC<RomIconBadgeProps> = ({
  icon,
  size = 27,
  onClick,
  title,
}) => {
  const code = normalizeIconCode(icon) ?? '89B0A07C7';
  const cells = code.split('').map((hex) => parseInt(hex, 16) & 0xf);

  const gridEl = (
    <span
      className={`rom-icon-grid ${onClick ? 'clickable' : ''}`}
      style={{ width: size, height: size }}
      title={title}
      onClick={onClick}
      role={onClick ? 'button' : undefined}
      tabIndex={onClick ? 0 : undefined}
      onKeyDown={
        onClick
          ? (e) => {
              if (e.key === 'Enter' || e.key === ' ') {
                e.preventDefault();
                onClick();
              }
            }
          : undefined
      }
    >
      {cells.map((colorIdx, idx) => (
        <span
          key={idx}
          className="rom-icon-cell"
          style={{ backgroundColor: RETRO_PALETTE[colorIdx].hex }}
        />
      ))}
    </span>
  );

  return gridEl;
};
