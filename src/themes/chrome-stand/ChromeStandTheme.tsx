import React from 'react';
import { Check } from 'lucide-react';
import { FlipDigit } from '../../components/FlipDigit';
import { formatSecondsToClock, getPhaseLabel } from '../../hooks/useFlipClockEngine';
import { ThemeRenderProps } from '../../types/app';
import './ChromeStandTheme.css';

export const ChromeStandTheme: React.FC<ThemeRenderProps> = ({
  digits,
  progress,
  isRunning,
  mode,
  phase,
  activeSubtask,
  onToggleRun,
  onCompleteActiveSubtask,
  onOpenSubtasks,
}) => {
  const hasSeconds = Boolean(digits.seconds);
  const cornerTag =
    mode === 'stopwatch'
      ? 'SW'
      : mode === 'timer'
        ? 'TM'
        : phase === 'focus'
          ? 'FC'
          : 'BR';

  return (
    <div className="cs-theme">
      <div
        className={`cs-sculpture ${hasSeconds ? 'cs-sculpture--six' : ''} ${
          isRunning ? 'cs-sculpture--running' : ''
        }`}
        onClick={onToggleRun}
        role="button"
        tabIndex={0}
        onKeyDown={(e) => {
          if (e.key === 'Enter') onToggleRun();
        }}
        title={isRunning ? 'Clique para pausar (Espaço)' : 'Clique para iniciar (Espaço)'}
      >
        {/* Top Chrome Crossbar & Hanging Rings */}
        <div className="cs-crossbar">
          <div className="cs-crossbar-cap cs-crossbar-cap--left" />
          <div className="cs-crossbar-rod" />
          <div className="cs-crossbar-cap cs-crossbar-cap--right" />
        </div>

        {/* Mechanical Flip Packs + Central Chrome Column */}
        <div className="cs-body-row">
          {/* Left Pack: HOURS */}
          <div className="cs-pack-wrapper">
            <div className="cs-hanger">
              <span className="cs-ring" />
            </div>
            <div className="cs-blade-pack">
              <div className="cs-pack-stack cs-pack-stack--top" />
              <div className="cs-pack-digits">
                <FlipDigit value={digits.hours[0]} className="cs-digit" />
                <FlipDigit value={digits.hours[1]} className="cs-digit" />
              </div>
              <div className="cs-pack-stack cs-pack-stack--bottom" />
              <span className="cs-corner-mark" title={getPhaseLabel(mode, phase)}>
                {cornerTag}
              </span>
            </div>
          </div>

          {/* Central Chrome Vertical Pillar */}
          <div className="cs-pillar-zone">
            <div className="cs-axle cs-axle--left" />
            <div className="cs-pillar">
              <div className="cs-pillar-cap" />
              <div className="cs-pillar-shaft" />
            </div>
            <div className="cs-axle cs-axle--right" />
          </div>

          {/* Right Pack: MINUTES */}
          <div className="cs-pack-wrapper">
            <div className="cs-hanger">
              <span className="cs-ring" />
            </div>
            <div className="cs-blade-pack">
              <div className="cs-pack-stack cs-pack-stack--top" />
              <div className="cs-pack-digits">
                <FlipDigit value={digits.minutes[0]} className="cs-digit" />
                <FlipDigit value={digits.minutes[1]} className="cs-digit" />
              </div>
              <div className="cs-pack-stack cs-pack-stack--bottom" />
            </div>
          </div>

          {/* Optional Third Pack: SECONDS (when 00:00:00 enabled) */}
          {hasSeconds && digits.seconds && (
            <>
              <div className="cs-connector-pin" />
              <div className="cs-pack-wrapper cs-pack-wrapper--sec">
                <div className="cs-hanger">
                  <span className="cs-ring" />
                </div>
                <div className="cs-blade-pack cs-blade-pack--sec">
                  <div className="cs-pack-stack cs-pack-stack--top" />
                  <div className="cs-pack-digits">
                    <FlipDigit value={digits.seconds[0]} className="cs-digit cs-digit--sec" />
                    <FlipDigit value={digits.seconds[1]} className="cs-digit cs-digit--sec" />
                  </div>
                  <div className="cs-pack-stack cs-pack-stack--bottom" />
                </div>
              </div>
            </>
          )}
        </div>

        {/* Domed Polished Chrome Pedestal */}
        <div className="cs-pedestal-wrap">
          <div className="cs-pedestal-neck" />
          <div className="cs-pedestal-dome">
            <div className="cs-dome-progress">
              <div
                className="cs-dome-progress-fill"
                style={{ width: `${Math.min(100, progress * 100)}%` }}
              />
            </div>
          </div>
          <div className="cs-pedestal-shadow" />
        </div>
      </div>

      {activeSubtask && (
        <div className="lg-active-subtask">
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
