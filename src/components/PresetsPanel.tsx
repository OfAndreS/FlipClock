import React, { useState } from 'react';
import { Minus, Plus, Trash2 } from 'lucide-react';
import { PomodoroPhase, PresetConfig } from '../types/app';
import { GlassSwitch } from './GlassSwitch';

interface PresetsPanelProps {
  presets: PresetConfig[];
  activePreset: PresetConfig;
  phase: PomodoroPhase;
  customTimerMinutes: number;
  autoStartNextPhase: boolean;
  onSelectPreset: (id: string) => void;
  onSelectPhase: (phase: PomodoroPhase) => void;
  onUpdateCustomTimerMinutes: (minutes: number) => void;
  onAddCustomPreset: (input: {
    name: string;
    mode: 'pomodoro' | 'timer';
    focusMinutes: number;
    shortBreakMinutes: number;
    longBreakMinutes: number;
    cyclesBeforeLongBreak: number;
  }) => void;
  onDeleteCustomPreset: (id: string) => void;
  onToggleAutoStart: () => void;
}

export const PresetsPanel: React.FC<PresetsPanelProps> = ({
  presets,
  activePreset,
  phase,
  customTimerMinutes,
  autoStartNextPhase,
  onSelectPreset,
  onSelectPhase,
  onUpdateCustomTimerMinutes,
  onAddCustomPreset,
  onDeleteCustomPreset,
  onToggleAutoStart,
}) => {
  const [creating, setCreating] = useState(false);
  const [name, setName] = useState('');
  const [mode, setMode] = useState<'pomodoro' | 'timer'>('pomodoro');
  const [focusMin, setFocusMin] = useState(30);
  const [shortMin, setShortMin] = useState(5);
  const [longMin, setLongMin] = useState(15);
  const [cycles, setCycles] = useState(4);

  const handleCreate = (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;
    onAddCustomPreset({
      name,
      mode,
      focusMinutes: focusMin,
      shortBreakMinutes: shortMin,
      longBreakMinutes: longMin,
      cyclesBeforeLongBreak: cycles,
    });
    setName('');
    setCreating(false);
  };

  return (
    <div className="drawer-section">
      <div className="drawer-header">
        <h3>Modos</h3>
        <button
          type="button"
          className="glass-pill-btn"
          onClick={() => setCreating((v) => !v)}
        >
          <Plus size={14} />
          <span>{creating ? 'Fechar' : 'Novo'}</span>
        </button>
      </div>

      {creating && (
        <form className="preset-creator" onSubmit={handleCreate}>
          <div className="creator-row">
            <input
              type="text"
              className="glass-input"
              placeholder="Nome do preset..."
              value={name}
              onChange={(e) => setName(e.target.value)}
            />
            <div className="segmented-glass">
              <button
                type="button"
                className={mode === 'pomodoro' ? 'is-active' : ''}
                onClick={() => setMode('pomodoro')}
              >
                Pomodoro
              </button>
              <button
                type="button"
                className={mode === 'timer' ? 'is-active' : ''}
                onClick={() => setMode('timer')}
              >
                Timer
              </button>
            </div>
          </div>

          <div className="creator-numbers">
            <label>
              <span>{mode === 'pomodoro' ? 'Foco (m)' : 'Min'}</span>
              <input
                type="number"
                min={1}
                max={180}
                className="glass-input"
                value={focusMin}
                onChange={(e) => setFocusMin(Number(e.target.value) || 1)}
              />
            </label>
            {mode === 'pomodoro' && (
              <>
                <label>
                  <span>Pausa (m)</span>
                  <input
                    type="number"
                    min={1}
                    max={60}
                    className="glass-input"
                    value={shortMin}
                    onChange={(e) => setShortMin(Number(e.target.value) || 1)}
                  />
                </label>
                <label>
                  <span>Longa (m)</span>
                  <input
                    type="number"
                    min={1}
                    max={90}
                    className="glass-input"
                    value={longMin}
                    onChange={(e) => setLongMin(Number(e.target.value) || 1)}
                  />
                </label>
                <label>
                  <span>Ciclos</span>
                  <input
                    type="number"
                    min={1}
                    max={8}
                    className="glass-input"
                    value={cycles}
                    onChange={(e) => setCycles(Number(e.target.value) || 1)}
                  />
                </label>
              </>
            )}
          </div>

          <button type="submit" className="glass-pill-btn glass-pill-btn--primary">
            Salvar
          </button>
        </form>
      )}

      <div className="preset-grid">
        {presets.map((preset) => {
          const selected = preset.id === activePreset.id;
          return (
            <div
              key={preset.id}
              className={`preset-card ${selected ? 'preset-card--active' : ''}`}
              onClick={() => onSelectPreset(preset.id)}
              role="button"
              tabIndex={0}
              onKeyDown={(e) => {
                if (e.key === 'Enter') onSelectPreset(preset.id);
              }}
            >
              <div className="preset-card-top">
                <span className="preset-name">{preset.name}</span>
                {!preset.builtIn && (
                  <button
                    type="button"
                    className="preset-del-btn"
                    onClick={(e) => {
                      e.stopPropagation();
                      onDeleteCustomPreset(preset.id);
                    }}
                    title="Excluir preset"
                  >
                    <Trash2 size={13} />
                  </button>
                )}
              </div>
              <span className="preset-desc">{preset.description}</span>
            </div>
          );
        })}
      </div>

      {activePreset.mode === 'pomodoro' && (
        <div className="preset-footer-bar">
          <div className="segmented-glass">
            <button
              type="button"
              className={phase === 'focus' ? 'is-active' : ''}
              onClick={() => onSelectPhase('focus')}
            >
              Foco · {activePreset.focusMinutes}m
            </button>
            <button
              type="button"
              className={phase === 'shortBreak' ? 'is-active' : ''}
              onClick={() => onSelectPhase('shortBreak')}
            >
              Curta · {activePreset.shortBreakMinutes}m
            </button>
            <button
              type="button"
              className={phase === 'longBreak' ? 'is-active' : ''}
              onClick={() => onSelectPhase('longBreak')}
            >
              Longa · {activePreset.longBreakMinutes}m
            </button>
          </div>

          <GlassSwitch
            checked={autoStartNextPhase}
            onChange={() => onToggleAutoStart()}
            label="Auto-iniciar"
          />
        </div>
      )}

      {activePreset.id === 'custom-timer' && (
        <div className="preset-footer-bar">
          <span className="stepper-label">Duração</span>
          <div className="timer-stepper">
            <button
              type="button"
              className="glass-pill-btn"
              onClick={() => onUpdateCustomTimerMinutes(customTimerMinutes - 5)}
            >
              -5m
            </button>
            <button
              type="button"
              className="glass-circle-btn glass-circle-btn--mini"
              onClick={() => onUpdateCustomTimerMinutes(customTimerMinutes - 1)}
            >
              <Minus size={13} />
            </button>
            <span className="stepper-value">{customTimerMinutes} min</span>
            <button
              type="button"
              className="glass-circle-btn glass-circle-btn--mini"
              onClick={() => onUpdateCustomTimerMinutes(customTimerMinutes + 1)}
            >
              <Plus size={13} />
            </button>
            <button
              type="button"
              className="glass-pill-btn"
              onClick={() => onUpdateCustomTimerMinutes(customTimerMinutes + 5)}
            >
              +5m
            </button>
          </div>
        </div>
      )}
    </div>
  );
};
