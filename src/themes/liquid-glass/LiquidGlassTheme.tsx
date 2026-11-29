import React from 'react';
import { FlipDigit } from '../../components/FlipDigit';
import { ThemeRenderProps } from '../../types/app';
import './LiquidGlassTheme.css';

export const LiquidGlassTheme: React.FC<ThemeRenderProps> = ({
  digits,
  progress,
  isRunning,
  mode,
  onToggleRun,
}) => {
  const hasSeconds = Boolean(digits.seconds);

  return (
    <div className="lg-theme">
      <div
        className={`lg-clock-stage ${isRunning ? 'lg-clock-stage--running' : ''} ${
          hasSeconds ? 'lg-clock-stage--six' : ''
        }`}
        onClick={onToggleRun}
        role="button"
        tabIndex={0}
        onKeyDown={(e) => {
          if (e.key === 'Enter') onToggleRun();
        }}
        title={isRunning ? 'Clique para pausar (Espaço)' : 'Clique para iniciar (Espaço)'}
      >
        <div className="lg-digit-group">
          <FlipDigit value={digits.hours[0]} compact={hasSeconds} />
          <FlipDigit value={digits.hours[1]} compact={hasSeconds} />
        </div>

        <div className={`lg-colon ${isRunning ? 'lg-colon--pulse' : ''}`}>
          <span />
          <span />
        </div>

        <div className="lg-digit-group">
          <FlipDigit value={digits.minutes[0]} compact={hasSeconds} />
          <FlipDigit value={digits.minutes[1]} compact={hasSeconds} />
        </div>

        {digits.seconds && (
          <>
            <div className={`lg-colon ${isRunning ? 'lg-colon--pulse' : ''}`}>
              <span />
              <span />
            </div>

            <div className="lg-digit-group">
              <FlipDigit value={digits.seconds[0]} compact />
              <FlipDigit value={digits.seconds[1]} compact />
            </div>
          </>
        )}
      </div>

      {/* Liquid glass progress filament */}
      <div
        className={`lg-progress-track ${progress > 0 || isRunning ? 'is-visible' : ''}`}
        aria-label="Progresso"
      >
        <div
          className={`lg-progress-fill ${mode === 'stopwatch' ? 'lg-progress-fill--stopwatch' : ''}`}
          style={{ width: `${Math.min(100, progress * 100)}%` }}
        />
      </div>
    </div>
  );
};
