import React, { useState } from 'react';
import { Cloud, CloudOff, RefreshCw } from 'lucide-react';
import { SyncStatusInfo } from '../types/app';
import { GlassSwitch } from './GlassSwitch';

interface SyncSheetProps {
  syncInfo: SyncStatusInfo;
  syncing: boolean;
  syncError: string | null;
  onConnect: (token: string, gistId?: string) => Promise<boolean>;
  onSyncNow: () => Promise<boolean>;
  onToggleAutoSync: (enabled: boolean) => Promise<void>;
  onDisconnect: () => Promise<void>;
}

function formatLastSynced(ts: number | null): string {
  if (!ts) return 'Ainda não sincronizado';
  const d = new Date(ts);
  const hh = String(d.getHours()).padStart(2, '0');
  const mm = String(d.getMinutes()).padStart(2, '0');
  const dd = String(d.getDate()).padStart(2, '0');
  const mo = String(d.getMonth() + 1).padStart(2, '0');
  return `${dd}/${mo} às ${hh}:${mm}`;
}

export const SyncSheet: React.FC<SyncSheetProps> = ({
  syncInfo,
  syncing,
  syncError,
  onConnect,
  onSyncNow,
  onToggleAutoSync,
  onDisconnect,
}) => {
  const [token, setToken] = useState('');
  const [gistId, setGistId] = useState('');

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!token.trim()) return;
    const ok = await onConnect(token.trim(), gistId.trim() || undefined);
    if (ok) {
      setToken('');
      setGistId('');
    }
  };

  return (
    <div className="sync-card">
      <div className="sync-card-head">
        <div className="sync-title-wrap">
          <Cloud size={14} />
          <span>Sincronização GitHub Gist (Privado)</span>
        </div>
        {syncInfo.connected && (
          <span className="sync-badge-on">Conectado</span>
        )}
      </div>

      {!syncInfo.connected ? (
        <form className="sync-form" onSubmit={handleSubmit}>
          <p className="sync-hint">
            Crie um Personal Access Token no GitHub com permissão <strong>gist</strong>. Ele fica salvo apenas neste dispositivo e encontra seu Gist automaticamente no Zorin, Windows 11 e Android.
          </p>
          <div className="sync-inputs-row">
            <input
              type="password"
              className="glass-input sync-token-input"
              placeholder="ghp_... (GitHub Token)"
              value={token}
              onChange={(e) => setToken(e.target.value)}
            />
            <input
              type="text"
              className="glass-input sync-gist-input"
              placeholder="Gist ID (opcional)"
              value={gistId}
              onChange={(e) => setGistId(e.target.value)}
            />
            <button
              type="submit"
              disabled={syncing || !token.trim()}
              className="glass-pill-btn glass-pill-btn--primary"
            >
              <RefreshCw size={13} className={syncing ? 'spin-icon' : ''} />
              <span>{syncing ? 'Conectando...' : 'Conectar'}</span>
            </button>
          </div>
        </form>
      ) : (
        <div className="sync-connected-body">
          <div className="sync-meta-line">
            <span>Token: <strong>{syncInfo.maskedToken}</strong></span>
            {syncInfo.gistId && (
              <span>Gist: <strong>{syncInfo.gistId.slice(0, 8)}…</strong></span>
            )}
            <span>Último sync: <strong>{formatLastSynced(syncInfo.lastSyncedAt)}</strong></span>
          </div>

          <div className="sync-actions-row">
            <GlassSwitch
              checked={syncInfo.autoSync}
              onChange={(val) => {
                onToggleAutoSync(val);
              }}
              label="Sync automático"
            />

            <div className="sync-btns">
              <button
                type="button"
                disabled={syncing}
                className="glass-pill-btn glass-pill-btn--primary"
                onClick={() => onSyncNow()}
              >
                <RefreshCw size={13} className={syncing ? 'spin-icon' : ''} />
                <span>{syncing ? 'Sincronizando...' : 'Sincronizar agora'}</span>
              </button>

              <button
                type="button"
                className="glass-pill-btn glass-pill-btn--ghost"
                onClick={() => onDisconnect()}
                title="Desconectar sincronização"
              >
                <CloudOff size={13} />
                <span>Desconectar</span>
              </button>
            </div>
          </div>
        </div>
      )}

      {syncError && <div className="sync-error">{syncError}</div>}
    </div>
  );
};
