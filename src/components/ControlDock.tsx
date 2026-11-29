import React from 'react';
import {
  BarChart3,
  Ellipsis,
  Palette,
  Pause,
  Play,
  RotateCcw,
  SkipForward,
  Timer,
  Volume2,
  VolumeX,
  Waves,
  X,
} from 'lucide-react';
import { ActivePanel, TimerMode } from '../types/app';

interface ControlDockProps {
  expanded: boolean;
  onToggleExpanded: () => void;
  isRunning: boolean;
  isAmbientActive: boolean;
  mode: TimerMode;
  activePanel: ActivePanel;
  onSelectPanel: (panel: ActivePanel) => void;
  onToggleRun: () => void;
  onReset: () => void;
  onSkip: () => void;
  soundEnabled: boolean;
  onToggleSound: () => void;
}

export const ControlDock: React.FC<ControlDockProps> = ({
  expanded,
  onToggleExpanded,
  isRunning,
  isAmbientActive,
  mode,
  activePanel,
  onSelectPanel,
  onToggleRun,
  onReset,
  onSkip,
  soundEnabled,
  onToggleSound,
}) => {
  const togglePanel = (panel: ActivePanel) => {
    onSelectPanel(activePanel === panel ? 'none' : panel);
  };

  if (!expanded) {
    return (
      <div className="dock-container">
        <button
          type="button"
          className={`glass-orb-trigger ${isRunning ? 'glass-orb-trigger--active' : ''}`}
          onClick={onToggleExpanded}
          title="Abrir controles"
          aria-label="Abrir controles"
        >
          <Ellipsis size={20} strokeWidth={2.2} />
        </button>
      </div>
    );
  }

  return (
    <div className="dock-container">
      <div className="glass-dock" role="toolbar" aria-label="Controles do FlipClock">
        <button
          type="button"
          className={`glass-circle-btn glass-circle-btn--primary ${isRunning ? 'is-running' : ''}`}
          onClick={onToggleRun}
          title={isRunning ? 'Pausar (Espaço)' : 'Iniciar (Espaço)'}
          aria-label={isRunning ? 'Pausar' : 'Iniciar'}
        >
          {isRunning ? (
            <Pause size={16} strokeWidth={2.4} />
          ) : (
            <Play size={16} strokeWidth={2.4} className="play-icon-offset" />
          )}
        </button>

        <button
          type="button"
          className="glass-circle-btn"
          onClick={onReset}
          title="Reiniciar (R)"
          aria-label="Reiniciar"
        >
          <RotateCcw size={15} strokeWidth={2.1} />
        </button>

        {mode === 'pomodoro' && (
          <button
            type="button"
            className="glass-circle-btn"
            onClick={onSkip}
            title="Avançar para próxima etapa"
            aria-label="Próxima etapa"
          >
            <SkipForward size={15} strokeWidth={2.1} />
          </button>
        )}

        <div className="dock-divider" />

        <button
          type="button"
          className={`glass-circle-btn ${activePanel === 'presets' ? 'is-selected' : ''}`}
          onClick={() => togglePanel('presets')}
          title="Modos e Presets"
          aria-label="Modos e Presets"
        >
          <Timer size={16} strokeWidth={2.1} />
        </button>

        <button
          type="button"
          className={`glass-circle-btn ${activePanel === 'ambient' ? 'is-selected' : ''} ${
            isAmbientActive ? 'is-ambient-on' : ''
          }`}
          onClick={() => togglePanel('ambient')}
          title="Som ambiente"
          aria-label="Som ambiente"
        >
          <Waves size={15} strokeWidth={2.1} />
        </button>

        <button
          type="button"
          className={`glass-circle-btn ${activePanel === 'stats' ? 'is-selected' : ''}`}
          onClick={() => togglePanel('stats')}
          title="Resumo diário"
          aria-label="Resumo diário"
        >
          <BarChart3 size={15} strokeWidth={2.1} />
        </button>

        <button
          type="button"
          className={`glass-circle-btn ${activePanel === 'themes' ? 'is-selected' : ''}`}
          onClick={() => togglePanel('themes')}
          title="Cores e Opções"
          aria-label="Cores e Opções"
        >
          <Palette size={15} strokeWidth={2.1} />
        </button>

        <button
          type="button"
          className={`glass-circle-btn ${!soundEnabled ? 'is-muted' : ''}`}
          onClick={onToggleSound}
          title={soundEnabled ? 'Silenciar alertas' : 'Ativar alertas'}
          aria-label={soundEnabled ? 'Silenciar alertas' : 'Ativar alertas'}
        >
          {soundEnabled ? <Volume2 size={15} strokeWidth={2.1} /> : <VolumeX size={15} strokeWidth={2.1} />}
        </button>

        <div className="dock-divider" />

        <button
          type="button"
          className="glass-circle-btn glass-circle-btn--subtle"
          onClick={onToggleExpanded}
          title="Recolher barra"
          aria-label="Recolher barra"
        >
          <X size={15} strokeWidth={2.2} />
        </button>
      </div>
    </div>
  );
};
