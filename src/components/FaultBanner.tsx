import React from 'react';
import { AlertTriangle, RotateCcw, Crosshair, FileCode, Copy, Sparkles } from 'lucide-react';
import { AssemblerDiagnostic } from '../core/assembler';
import { CpuFault } from '../core/cpu';
import { formatHexAddr } from '../core/memoryMap';

interface FaultBannerProps {
  cpuFault: CpuFault | null;
  asmErrors: AssemblerDiagnostic[];
  memSize: number;
  faultSourceLine: number | null;
  onJumpToLine: (line: number) => void;
  onJumpToAddress: (addr: number) => void;
  onResetCpu: () => void;
  onCopyError: () => void;
  onAskAboutError: () => void;
}

export const FaultBanner: React.FC<FaultBannerProps> = ({
  cpuFault,
  asmErrors,
  memSize,
  faultSourceLine,
  onJumpToLine,
  onJumpToAddress,
  onResetCpu,
  onCopyError,
  onAskAboutError,
}) => {
  if (!cpuFault && asmErrors.length === 0) return null;
  const errorActions = (
    <>
      <button type="button" className="btn-fault-action" onClick={onCopyError}>
        <Copy size={14} /> Copy error
      </button>
      <button type="button" className="btn-fault-action" onClick={onAskAboutError}>
        <Sparkles size={14} /> Ask AI about error
      </button>
    </>
  );

  return (
    <div className="fault-banner" role="alert">
      {cpuFault && (
        <div className="fault-section">
          <div className="fault-header">
            <div className="fault-title-row">
              <AlertTriangle size={18} className="fault-icon" />
              <strong>CPU HARDWARE FAULT — {cpuFault.title}</strong>
              <span className="fault-code-pill">{cpuFault.code}</span>
            </div>
            <div className="fault-actions">
              {errorActions}
              {faultSourceLine && faultSourceLine > 0 && (
                <button
                  type="button"
                  className="btn-fault-action"
                  onClick={() => onJumpToLine(faultSourceLine)}
                >
                  <FileCode size={14} /> Line {faultSourceLine}
                </button>
              )}
              {cpuFault.pc >= 0 && cpuFault.pc < memSize && (
                <button
                  type="button"
                  className="btn-fault-action"
                  onClick={() => onJumpToAddress(cpuFault.pc)}
                >
                  <Crosshair size={14} /> Inspect PC ({formatHexAddr(cpuFault.pc, memSize)})
                </button>
              )}
              <button type="button" className="btn-fault-reset" onClick={onResetCpu}>
                <RotateCcw size={14} /> Reset CPU
              </button>
            </div>
          </div>

          <p className="fault-message">{cpuFault.message}</p>

          <div className="fault-register-strip">
            <span>
              Cycle: <code>{cpuFault.cycle.toLocaleString()}</code>
            </span>
            <span>
              Faulting PC: <code>{cpuFault.pc}</code> (
              <code>{formatHexAddr(cpuFault.pc, memSize)}</code>)
            </span>
            {cpuFault.instruction && (
              <span>
                Decoded SUBLEQ:{' '}
                <code className={cpuFault.operandName === 'A' ? 'bad-op' : ''}>
                  A={cpuFault.instruction[0]}
                </code>{' '}
                <code className={cpuFault.operandName === 'B' ? 'bad-op' : ''}>
                  B={cpuFault.instruction[1]}
                </code>{' '}
                <code className={cpuFault.operandName === 'C' ? 'bad-op' : ''}>
                  C={cpuFault.instruction[2]}
                </code>
              </span>
            )}
            {cpuFault.badAddress !== undefined && (
              <span>
                Invalid Target: <code className="bad-op">{cpuFault.badAddress}</code>
              </span>
            )}
          </div>
        </div>
      )}

      {asmErrors.length > 0 && (
        <div className="fault-section">
          <div className="fault-header">
            <div className="fault-title-row">
              <AlertTriangle size={18} className="fault-icon" />
              <strong>ASSEMBLER ERROR ({asmErrors.length}) — Fix errors below to load program</strong>
            </div>
            {!cpuFault && <div className="fault-actions">{errorActions}</div>}
          </div>
          <ul className="asm-error-list">
            {asmErrors.slice(0, 6).map((err, i) => (
              <li key={`${err.line}-${err.column}-${i}`}>
                <button
                  type="button"
                  className="asm-err-link"
                  onClick={() => onJumpToLine(err.line)}
                >
                  Line {err.line}:{err.column}
                </button>
                <span>{err.message}</span>
              </li>
            ))}
            {asmErrors.length > 6 && (
              <li className="asm-err-more">…and {asmErrors.length - 6} more errors.</li>
            )}
          </ul>
        </div>
      )}
    </div>
  );
};
