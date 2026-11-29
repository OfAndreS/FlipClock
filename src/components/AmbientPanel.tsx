import React from 'react';
import { CloudRain, Flame, Radio, Volume1, VolumeX, Waves } from 'lucide-react';
import { AmbientPreset, AppSettings } from '../types/app';
import { GlassSwitch } from './GlassSwitch';

interface AmbientPanelProps {
  settings: AppSettings;
  isAmbientActive: boolean;
  onUpdateSettings: (patch: Partial<AppSettings>) => void;
}

const AMBIENT_OPTIONS: {
  id: AmbientPreset;
  label: string;
  Icon: React.FC<{ size?: number }>;
}[] = [
  { id: 'off', label: 'Off', Icon: VolumeX },
  { id: 'brown', label: 'Brown', Icon: Flame },
  { id: 'rain', label: 'Chuva', Icon: CloudRain },
  { id: 'pink', label: 'Pink', Icon: Radio },
  { id: 'ocean', label: 'Oceano', Icon: Waves },
];

export const AmbientPanel: React.FC<AmbientPanelProps> = ({
  settings,
  isAmbientActive,
  onUpdateSettings,
}) => {
  const volumePct = Math.round(settings.ambientVolume * 100);

  return (
    <div className="drawer-section">
      <div className="drawer-header">
        <div className="drawer-title-inline">
          <h3>Ambiente</h3>
          {settings.ambientPreset !== 'off' && (
            <span className={`drawer-meta-pill ${isAmbientActive ? 'is-live' : ''}`}>
              {isAmbientActive ? 'Ativo' : 'Em espera'}
            </span>
          )}
        </div>
      </div>

      <div className="ambient-grid">
        {AMBIENT_OPTIONS.map(({ id, label, Icon }) => {
          const selected = settings.ambientPreset === id;
          return (
            <button
              key={id}
              type="button"
              className={`ambient-chip ${selected ? 'is-active' : ''}`}
              onClick={() => onUpdateSettings({ ambientPreset: id })}
            >
              <Icon size={14} />
              <span>{label}</span>
            </button>
          );
        })}
      </div>

      <div className="ambient-controls-row">
        <div className="volume-slider-group">
          <Volume1 size={14} className="volume-icon" />
          <input
            type="range"
            min={0}
            max={100}
            value={volumePct}
            className="glass-slider"
            aria-label="Volume do som ambiente"
            onChange={(e) =>
              onUpdateSettings({ ambientVolume: Number(e.target.value) / 100 })
            }
          />
          <span className="volume-pct">{volumePct}%</span>
        </div>

        <GlassSwitch
          checked={settings.ambientOnlyWhileFocus}
          onChange={(val) => onUpdateSettings({ ambientOnlyWhileFocus: val })}
          label="Só em foco"
        />
      </div>
    </div>
  );
};
