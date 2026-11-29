import React, { useState } from 'react';
import { Check, Plus, Target, Trash2 } from 'lucide-react';
import { formatSecondsToClock } from '../hooks/useFlipClockEngine';
import { Subtask } from '../types/app';

interface SubtasksPanelProps {
  subtasks: Subtask[];
  activeSubtaskId: string | null;
  totalFocusedSecondsToday: number;
  onAddSubtask: (title: string, estimatedMinutes?: number) => void;
  onSelectActive: (id: string | null) => void;
  onToggleComplete: (id: string) => void;
  onDelete: (id: string) => void;
  onClearCompleted: () => void;
}

export const SubtasksPanel: React.FC<SubtasksPanelProps> = ({
  subtasks,
  activeSubtaskId,
  totalFocusedSecondsToday,
  onAddSubtask,
  onSelectActive,
  onToggleComplete,
  onDelete,
  onClearCompleted,
}) => {
  const [title, setTitle] = useState('');
  const [estimateMin, setEstimateMin] = useState('');

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!title.trim()) return;
    const parsedMin = Number(estimateMin);
    onAddSubtask(title, Number.isFinite(parsedMin) && parsedMin > 0 ? parsedMin : undefined);
    setTitle('');
    setEstimateMin('');
  };

  const completedCount = subtasks.filter((t) => t.completed).length;

  return (
    <div className="drawer-section">
      <div className="drawer-header">
        <div className="drawer-title-inline">
          <h3>Sub-tasks</h3>
          <span className="drawer-meta-pill">
            {completedCount}/{subtasks.length} · {formatSecondsToClock(totalFocusedSecondsToday)}
          </span>
        </div>
        {completedCount > 0 && (
          <button
            type="button"
            className="glass-pill-btn glass-pill-btn--ghost"
            onClick={onClearCompleted}
          >
            Limpar
          </button>
        )}
      </div>

      <form className="subtask-form" onSubmit={handleSubmit}>
        <input
          type="text"
          className="glass-input subtask-input-title"
          placeholder="Nova sub-task..."
          value={title}
          onChange={(e) => setTitle(e.target.value)}
        />
        <input
          type="number"
          min={1}
          max={240}
          className="glass-input subtask-input-min"
          placeholder="min"
          title="Meta opcional em minutos"
          value={estimateMin}
          onChange={(e) => setEstimateMin(e.target.value)}
        />
        <button type="submit" className="glass-pill-btn glass-pill-btn--primary" title="Adicionar">
          <Plus size={15} />
        </button>
      </form>

      <div className="subtask-list">
        {subtasks.length === 0 ? (
          <div className="empty-state">
            Nenhuma sub-task adicionada.
          </div>
        ) : (
          subtasks.map((task) => {
            const isActive = task.id === activeSubtaskId;
            const pct =
              task.estimatedSeconds && task.estimatedSeconds > 0
                ? Math.min(100, (task.elapsedSeconds / task.estimatedSeconds) * 100)
                : 0;

            return (
              <div
                key={task.id}
                className={`subtask-item ${isActive ? 'subtask-item--active' : ''} ${
                  task.completed ? 'subtask-item--done' : ''
                }`}
              >
                <button
                  type="button"
                  className={`subtask-checkbox ${task.completed ? 'is-checked' : ''}`}
                  onClick={() => onToggleComplete(task.id)}
                  aria-label="Marcar concluída"
                >
                  {task.completed && <Check size={12} strokeWidth={3} />}
                </button>

                <div
                  className="subtask-body"
                  onClick={() => {
                    if (!task.completed) onSelectActive(isActive ? null : task.id);
                  }}
                >
                  <div className="subtask-top-row">
                    <span className="subtask-name">{task.title}</span>
                    <span className="subtask-duration">
                      {formatSecondsToClock(task.elapsedSeconds)}
                      {task.estimatedSeconds
                        ? ` / ${formatSecondsToClock(task.estimatedSeconds)}`
                        : ''}
                    </span>
                  </div>
                  {task.estimatedSeconds ? (
                    <div className="subtask-mini-bar">
                      <div className="subtask-mini-fill" style={{ width: `${pct}%` }} />
                    </div>
                  ) : null}
                </div>

                {!task.completed && (
                  <button
                    type="button"
                    className={`subtask-action-btn ${isActive ? 'is-focused' : ''}`}
                    onClick={() => onSelectActive(isActive ? null : task.id)}
                    title={isActive ? 'Em acompanhamento' : 'Acompanhar esta sub-task'}
                  >
                    <Target size={14} />
                  </button>
                )}

                <button
                  type="button"
                  className="subtask-action-btn subtask-action-btn--danger"
                  onClick={() => onDelete(task.id)}
                  title="Remover sub-task"
                >
                  <Trash2 size={14} />
                </button>
              </div>
            );
          })
        )}
      </div>
    </div>
  );
};
