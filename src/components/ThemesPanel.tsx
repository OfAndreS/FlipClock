import React from 'react';
import { AppSettings, GlassTint } from '../types/app';
import { GlassSwitch } from './GlassSwitch';

interface ThemesPanelProps {
  settings: AppSettings;
  onUpdateSettings: (patch: Partial<AppSettings>) => void;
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

export const ThemesPanel: React.FC<ThemesPanelProps> = ({
  settings,
  onUpdateSettings,
}) => {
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
    </div>
  );
};
