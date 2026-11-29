import React from 'react';
import { Check } from 'lucide-react';
import { FlipDigit } from '../../components/FlipDigit';
import { formatSecondsToClock, getPhaseLabel } from '../../hooks/useFlipClockEngine';
import { ThemeRenderProps } from '../../types/app';
import './RetroSquareTheme.css';

const DIAL_TICKS = Array.from({ length: 12 }, (_, i) => i);

export const RetroSquareTheme: React.FC<ThemeRenderProps> = ({
  digits,
  displaySeconds,
  progress,
  isRunning,
  mode,
  phase,
  cycleCount,
  cyclesBeforeLongBreak,
  activePresetName,
  activeSubtask,
  onToggleRun,
  onCompleteActiveSubtask,
  onOpenSubtasks,
}) => {
  const phaseLabel = getPhaseLabel(mode, phase).toUpperCase();
  const topHeaderText =
    mode === 'pomodoro'
      ? `${activePresetName.toUpperCase()} · ${cycleCount}/${cyclesBeforeLongBreak}`
      : activePresetName.toUpperCase();

  // Analog dial hand angles: smooth seconds hand + progress minute hand
  const secVal = displaySeconds % 60;
  const secondAngle = secVal * 6;
  const progressAngle = progress * 360;
  const hasSeconds = Boolean(digits.seconds);

  return (
    <div className="rs-theme">
      <div
        className={`rs-housing ${isRunning ? 'rs-housing--running' : ''}`}
        onClick={onToggleRun}
        role="button"
        tabIndex={0}
        onKeyDown={(e) => {
          if (e.key === 'Enter') onToggleRun();
        }}
        title={isRunning ? 'Clique para pausar (Espaço)' : 'Clique para iniciar (Espaço)'}
      >
        <div className="rs-face">
          {/* Top wide recessed flip banner (inspired by the '2022' slot) */}
          <div className="rs-top-bar">
            <span className="rs-top-label">{topHeaderText}</span>
          </div>

          {/* 2x2 Recessed Grid */}
          <div className="rs-grid">
            {/* Left column: Hours flip card + Analog dial */}
            <div className="rs-col-left">
              <div className="rs-slot rs-slot--hours">
                <div className="rs-pair">
                  <FlipDigit value={digits.hours[0]} className="rs-digit rs-digit--sm" />
                  <FlipDigit value={digits.hours[1]} className="rs-digit rs-digit--sm" />
                </div>
                <span className="rs-unit-tag">HR</span>
              </div>

              <div className="rs-slot rs-slot--analog" aria-hidden="true">
                <svg className="rs-analog-svg" viewBox="0 0 100 100">
                  <circle cx="50" cy="50" r="46" className="rs-dial-bg" />
                  {DIAL_TICKS.map((tick) => {
                    const angle = tick * 30;
                    const isMajor = tick % 3 === 0;
                    return (
                      <line
                        key={tick}
                        x1="50"
                        y1={isMajor ? 9 : 11}
                        x2="50"
                        y2={isMajor ? 20 : 17}
                        transform={`rotate(${angle} 50 50)`}
                        className={isMajor ? 'rs-tick-major' : 'rs-tick-minor'}
                      />
                    );
                  })}

                  {/* Progress / minute hand */}
                  <line
                    x1="50"
                    y1="50"
                    x2="50"
                    y2="24"
                    transform={`rotate(${progressAngle} 50 50)`}
                    className="rs-hand-main"
                  />

                  {/* Seconds hand */}
                  <line
                    x1="50"
                    y1="58"
                    x2="50"
                    y2="16"
                    transform={`rotate(${secondAngle} 50 50)`}
                    className="rs-hand-sec"
                  />
                  <circle cx="50" cy="50" r="3.4" className="rs-hand-cap" />
                </svg>
              </div>
            </div>

            {/* Right column: Big Minutes flip card + Bottom Seconds/Phase card */}
            <div className="rs-col-right">
              <div className="rs-slot rs-slot--minutes">
                <div className="rs-pair rs-pair--big">
                  <FlipDigit value={digits.minutes[0]} className="rs-digit rs-digit--lg" />
                  <FlipDigit value={digits.minutes[1]} className="rs-digit rs-digit--lg" />
                </div>
                <span className="rs-unit-tag">MIN</span>
              </div>

              <div className="rs-slot rs-slot--status">
                {hasSeconds && digits.seconds ? (
                  <div className="rs-status-seconds">
                    <div className="rs-pair">
                      <FlipDigit value={digits.seconds[0]} className="rs-digit rs-digit--xs" />
                      <FlipDigit value={digits.seconds[1]} className="rs-digit rs-digit--xs" />
                    </div>
                    <span className="rs-sec-badge">SEC</span>
                  </div>
                ) : (
                  <div className="rs-status-text-box">
                    <span className="rs-status-main">{phaseLabel}</span>
                    <span className="rs-status-sub">{isRunning ? 'ON' : 'HOLD'}</span>
                  </div>
                )}

                {/* Signature warm red/orange accent strip from reference clock */}
                <div className="rs-accent-rail">
                  <div
                    className="rs-accent-fill"
                    style={{ width: `${Math.max(12, Math.min(100, progress * 100))}%` }}
                  />
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>

      {activeSubtask && (
        <div className="lg-active-subtask rs-subtask-chip">
          <button
            type="button"
            className="lg-subtask-check"
            onClick={(e) => {
              e.stopPropagation();
              onCompleteActiveSubtask?.();
            }}
            title="Concluir sub-task atual"
          >
            <Check size={12} strokeWidth={2.8} />
          </button>

          <button
            type="button"
            className="lg-subtask-info"
            onClick={onOpenSubtasks}
            title="Gerenciar sub-tasks"
          >
            <span className="lg-subtask-title">{activeSubtask.title}</span>
            <span className="lg-subtask-time">
              {formatSecondsToClock(activeSubtask.elapsedSeconds)}
              {activeSubtask.estimatedSeconds
                ? ` / ${formatSecondsToClock(activeSubtask.estimatedSeconds)}`
                : ''}
            </span>
          </button>
        </div>
      )}
    </div>
  );
};
