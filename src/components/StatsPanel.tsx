import React from 'react';
import { Minus, Plus } from 'lucide-react';
import { formatDurationShort } from '../hooks/useFlipClockEngine';

interface DayPoint {
  key: string;
  label: string;
  focusedSeconds: number;
  completedCycles: number;
  isToday: boolean;
}

interface StatsPanelProps {
  todaySeconds: number;
  todayCycles: number;
  streakDays: number;
  last7Days: DayPoint[];
  dailyGoalMinutes: number;
  onUpdateDailyGoal: (minutes: number) => void;
}

export const StatsPanel: React.FC<StatsPanelProps> = ({
  todaySeconds,
  todayCycles,
  streakDays,
  last7Days,
  dailyGoalMinutes,
  onUpdateDailyGoal,
}) => {
  const goalSeconds = Math.max(30, dailyGoalMinutes) * 60;
  const goalPct = Math.min(100, Math.round((todaySeconds / goalSeconds) * 100));
  const maxBarSeconds = Math.max(
    goalSeconds,
    ...last7Days.map((d) => d.focusedSeconds),
    60
  );

  const stepGoal = (delta: number) => {
    const next = Math.max(30, Math.min(720, dailyGoalMinutes + delta));
    onUpdateDailyGoal(next);
  };

  return (
    <div className="drawer-section">
      <div className="drawer-header">
        <h3>Resumo</h3>
        <div className="goal-stepper">
          <span className="goal-label">Meta</span>
          <button
            type="button"
            className="glass-circle-btn glass-circle-btn--mini"
            onClick={() => stepGoal(-30)}
            aria-label="Diminuir meta diária"
          >
            <Minus size={12} />
          </button>
          <span className="goal-value">{formatDurationShort(goalSeconds)}</span>
          <button
            type="button"
            className="glass-circle-btn glass-circle-btn--mini"
            onClick={() => stepGoal(30)}
            aria-label="Aumentar meta diária"
          >
            <Plus size={12} />
          </button>
        </div>
      </div>

      <div className="stats-kpi-row">
        <div className="stats-kpi-card stats-kpi-card--wide">
          <div className="kpi-top">
            <span className="kpi-label">Hoje</span>
            <span className="kpi-pct">{goalPct}%</span>
          </div>
          <span className="kpi-value">{formatDurationShort(todaySeconds)}</span>
          <div className="kpi-bar-track">
            <div className="kpi-bar-fill" style={{ width: `${goalPct}%` }} />
          </div>
        </div>

        <div className="stats-kpi-card">
          <span className="kpi-label">Ciclos</span>
          <span className="kpi-value">{todayCycles}</span>
        </div>

        <div className="stats-kpi-card">
          <span className="kpi-label">Sequência</span>
          <span className="kpi-value">{streakDays}d</span>
        </div>
      </div>

      <div className="stats-chart" aria-label="Últimos 7 dias">
        {last7Days.map((day) => {
          const heightPct =
            day.focusedSeconds > 0
              ? Math.max(10, Math.round((day.focusedSeconds / maxBarSeconds) * 100))
              : 0;
          return (
            <div
              key={day.key}
              className={`stats-bar-col ${day.isToday ? 'is-today' : ''}`}
              title={`${day.label}: ${formatDurationShort(day.focusedSeconds)}`}
            >
              <div className="stats-bar-track">
                {heightPct > 0 && (
                  <div
                    className="stats-bar-fill"
                    style={{ height: `${heightPct}%` }}
                  />
                )}
              </div>
              <span className="stats-bar-label">{day.label}</span>
            </div>
          );
        })}
      </div>
    </div>
  );
};
