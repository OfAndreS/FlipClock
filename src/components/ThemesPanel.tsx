import React from 'react';
import { Gauge, RotateCw } from 'lucide-react';
import { AppSettings, GlassTint, PerformanceMode } from '../types/app';
import { GlassSwitch } from './GlassSwitch';

interface ThemesPanelProps {
  settings: AppSettings;
  performanceMode: PerformanceMode;
  needsRestartForGpu: boolean;
  onUpdateSettings: (patch: Partial<AppSettings>) => void;
  onChangePerformanceMode: (mode: PerformanceMode) => void;
  onRelaunchApp: () => void;
}

const GLASS_TINTS: { id: GlassTint; label: string; swatch: string }[] = [
  {
    id: 'obsidian',
    label: 'Obsidian',
    swatch: 'linear-gradient(135deg, #4b78c8, #141a2b)',
  },
  {
    id: 'aurora',
    label: 'Aurora',
    swatch: 'linear-gradient(135deg, #3ad2c2, #1b3656)',
  },
  {
    id: 'frost',
    label: 'Frost',
    swatch: 'linear-gradient(135deg, #b8d2f0, #3b4b68)',
  },
  {
    id: 'amber',
    label: 'Amber',
    swatch: 'linear-gradient(135deg, #e59a56, #2c1e18)',
  },
  {
    id: 'amethyst',
    label: 'Amethyst',
    swatch: 'linear-gradient(135deg, #a878ff, #231838)',
  },
  {
    id: 'rose',
    label: 'Rose',
    swatch: 'linear-gradient(135deg, #e87a98, #301622)',
  },
  {
    id: 'emerald',
    label: 'Emerald',
    swatch: 'linear-gradient(135deg, #4cd498, #132820)',
  },
  {
    id: 'graphite',
    label: 'Graphite',
    swatch: 'linear-gradient(135deg, #a0a8b4, #181a1e)',
  },
];

const PERF_OPTIONS: { id: PerformanceMode; label: string; hint: string }[] = [
  {
    id: 'full',
    label: 'Completo',
    hint: 'Blur de vidro e animações contínuas com aceleração GPU (salvo só neste PC).',
  },
  {
    id: 'balanced',
    label: 'Equilibrado',
    hint: 'Orbs leves e pausa automática sem foco — ~0% GPU ao jogar ou em outra janela.',
  },
  {
    id: 'ultra',
    label: 'Ultra Eco',
    hint: 'Fundo estático, sem blur pesado e GPU desativada (0 MB VRAM / menor RAM).',
  },
];

export const ThemesPanel: React.FC<ThemesPanelProps> = ({
  settings,
  performanceMode,
  needsRestartForGpu,
  onUpdateSettings,
  onChangePerformanceMode,
  onRelaunchApp,
}) => {
  const activePerf = PERF_OPTIONS.find((o) => o.id === performanceMode) ?? PERF_OPTIONS[1];

  return (
    <div className="drawer-section">
      <div className="drawer-header">
        <h3>Liquid Glass</h3>
      </div>

      <div className="tint-grid">
        {GLASS_TINTS.map((tint) => (
          <button
            key={tint.id}
            type="button"
            className={`tint-chip ${settings.glassTint === tint.id ? 'is-active' : ''}`}
            onClick={() => onUpdateSettings({ glassTint: tint.id })}
          >
            <span className="tint-dot" style={{ background: tint.swatch }} />
            <span>{tint.label}</span>
          </button>
        ))}
      </div>

      <div className="switches-bar">
        <GlassSwitch
          checked={settings.showSeconds}
          onChange={(val) => onUpdateSettings({ showSeconds: val })}
          label="Segundos (00:00:00)"
        />
        <GlassSwitch
          checked={settings.flipSoundEnabled}
          onChange={(val) => onUpdateSettings({ flipSoundEnabled: val })}
          label="Som do flip"
        />
        <GlassSwitch
          checked={settings.soundEnabled}
          onChange={(val) => onUpdateSettings({ soundEnabled: val })}
          label="Alerta sonoro"
        />
      </div>

      <div className="perf-mode-bar">
        <div className="perf-mode-row">
          <span className="perf-mode-label-wrap">
            <Gauge size={13} />
            <span>Otimização</span>
          </span>

          <div className="segmented-glass" role="radiogroup" aria-label="Nível de otimização">
            {PERF_OPTIONS.map((opt) => (
              <button
                key={opt.id}
                type="button"
                role="radio"
                aria-checked={performanceMode === opt.id}
                className={performanceMode === opt.id ? 'is-active' : ''}
                onClick={() => onChangePerformanceMode(opt.id)}
              >
                {opt.label}
              </button>
            ))}
          </div>
        </div>

        <div className="perf-mode-meta">
          <span>{activePerf.hint}</span>
          {needsRestartForGpu && (
            <button
              type="button"
              className="glass-pill-btn glass-pill-btn--primary perf-relaunch-btn"
              onClick={onRelaunchApp}
              title="Reinicia o FlipClock para ativar ou desativar o processo de GPU"
            >
              <RotateCw size={11} />
              <span>Reiniciar p/ aplicar GPU</span>
            </button>
          )}
        </div>
      </div>
    </div>
  );
};
