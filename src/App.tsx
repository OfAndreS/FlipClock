import React, { Suspense, lazy, useEffect, useRef, useState } from 'react';
import { Check, ChevronDown, Minus, Moon, Pencil, Pin, PinOff, Plus, Sun, X } from 'lucide-react';
import { AmbientPanel } from './components/AmbientPanel';
import { ControlDock } from './components/ControlDock';
import { PresetsPanel } from './components/PresetsPanel';
import { ThemesPanel } from './components/ThemesPanel';
import { getPhaseLabel, useFlipClockEngine } from './hooks/useFlipClockEngine';
import {
  initMobileChrome,
  isDesktop,
  isNativeMobile,
  setKeepAwake,
  subscribeBackButton,
} from './platform';
import { resolveTheme } from './themes/registry';
import { ActivePanel, PerformanceMode } from './types/app';

const StatsOverlay = lazy(() =>
  import('./components/StatsOverlay').then((m) => ({ default: m.StatsOverlay }))
);

const LOCAL_PERF_KEY = 'flipclock_perf_mode_v1';
const LOCAL_AWAKE_KEY = 'flipclock_keep_awake_v1';

function readLocalPerfMode(): PerformanceMode {
  try {
    const raw = window.localStorage.getItem(LOCAL_PERF_KEY);
    if (raw === 'full' || raw === 'balanced' || raw === 'ultra') return raw;
  } catch {
    // ignore
  }
  return 'balanced';
}

function readLocalKeepAwake(): boolean {
  try {
    const raw = window.localStorage.getItem(LOCAL_AWAKE_KEY);
    if (raw === '0') return false;
    if (raw === '1') return true;
  } catch {
    // ignore
  }
  return isNativeMobile();
}

export const App: React.FC = () => {
  const desktop = isDesktop();
  const nativeMobile = isNativeMobile();

  const [performanceMode, setPerformanceMode] = useState<PerformanceMode>(readLocalPerfMode);
  const [bootPerformanceMode, setBootPerformanceMode] = useState<PerformanceMode>(performanceMode);
  const [isWindowIdle, setIsWindowIdle] = useState<boolean>(false);
  const [keepAwake, setKeepAwakeState] = useState<boolean>(readLocalKeepAwake);

  const engine = useFlipClockEngine(performanceMode);
  const [dockExpanded, setDockExpanded] = useState(false);
  const [activePanel, setActivePanel] = useState<ActivePanel>('none');
  const [groupMenuOpen, setGroupMenuOpen] = useState(false);
  const [noteEditing, setNoteEditing] = useState(false);
  const [alwaysOnTop, setAlwaysOnTop] = useState(false);

  const groupMenuRef = useRef<HTMLDivElement | null>(null);
  const activeTheme = resolveTheme(engine.settings.themeId);
  const ThemeComponent = activeTheme.Component;

  useEffect(() => {
    initMobileChrome().catch(() => {});
    window.flipClockAPI?.getAlwaysOnTop().then(setAlwaysOnTop).catch(() => {});
    window.flipClockAPI
      ?.getPerformanceInfo()
      .then((info) => {
        setPerformanceMode(info.mode);
        setBootPerformanceMode(info.bootMode);
      })
      .catch(() => {});
  }, []);

  // Keep screen awake on mobile when desk-clock mode is enabled
  useEffect(() => {
    if (desktop) return;
    setKeepAwake(keepAwake && !isWindowIdle).catch(() => {});
    return () => {
      setKeepAwake(false).catch(() => {});
    };
  }, [desktop, keepAwake, isWindowIdle]);

  // Handle Android hardware/gesture back button gracefully
  useEffect(() => {
    return subscribeBackButton(() => {
      if (noteEditing) {
        setNoteEditing(false);
        return true;
      }
      if (groupMenuOpen) {
        setGroupMenuOpen(false);
        return true;
      }
      if (activePanel !== 'none') {
        setActivePanel('none');
        return true;
      }
      if (dockExpanded) {
        setDockExpanded(false);
        return true;
      }
      return false;
    });
  }, [noteEditing, groupMenuOpen, activePanel, dockExpanded]);

  const handleToggleKeepAwake = () => {
    setKeepAwakeState((prev) => {
      const next = !prev;
      try {
        window.localStorage.setItem(LOCAL_AWAKE_KEY, next ? '1' : '0');
      } catch {
        // ignore
      }
      return next;
    });
  };

  // Track window focus/visibility so animations pause automatically while gaming or unfocused
  useEffect(() => {
    const syncIdle = () => {
      setIsWindowIdle(document.hidden || !document.hasFocus());
    };
    syncIdle();
    window.addEventListener('blur', syncIdle);
    window.addEventListener('focus', syncIdle);
    document.addEventListener('visibilitychange', syncIdle);
    return () => {
      window.removeEventListener('blur', syncIdle);
      window.removeEventListener('focus', syncIdle);
      document.removeEventListener('visibilitychange', syncIdle);
    };
  }, []);

  const handleChangePerformanceMode = (mode: PerformanceMode) => {
    setPerformanceMode(mode);
    try {
      window.localStorage.setItem(LOCAL_PERF_KEY, mode);
    } catch {
      // ignore
    }
    window.flipClockAPI
      ?.setPerformanceMode(mode)
      .then((info) => {
        setPerformanceMode(info.mode);
        setBootPerformanceMode(info.bootMode);
      })
      .catch(() => {});
  };

  const handleRelaunchApp = () => {
    window.flipClockAPI?.relaunch().catch(() => {});
  };

  const needsRestartForGpu =
    Boolean(window.flipClockAPI) &&
    (performanceMode === 'ultra') !== (bootPerformanceMode === 'ultra');

  // Close group popover on outside click/tap
  useEffect(() => {
    if (!groupMenuOpen) return;
    const onPointerDown = (e: PointerEvent) => {
      if (groupMenuRef.current && !groupMenuRef.current.contains(e.target as Node)) {
        setGroupMenuOpen(false);
      }
    };
    window.addEventListener('pointerdown', onPointerDown);
    return () => window.removeEventListener('pointerdown', onPointerDown);
  }, [groupMenuOpen]);

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      const target = e.target as HTMLElement | null;
      if (
        target &&
        (target.tagName === 'INPUT' ||
          target.tagName === 'TEXTAREA' ||
          target.isContentEditable)
      ) {
        return;
      }

      if (e.code === 'Space' && activePanel !== 'stats') {
        e.preventDefault();
        engine.toggleRun();
      } else if ((e.key === 'r' || e.key === 'R') && activePanel !== 'stats') {
        e.preventDefault();
        engine.resetTimer();
      } else if (e.key === 'Escape') {
        if (groupMenuOpen) {
          setGroupMenuOpen(false);
        } else if (activePanel !== 'none') {
          setActivePanel('none');
        } else if (dockExpanded) {
          setDockExpanded(false);
        }
      }
    };

    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [engine, activePanel, dockExpanded, groupMenuOpen]);

  const handleToggleDock = () => {
    setDockExpanded((prev) => {
      const next = !prev;
      if (!next) {
        setActivePanel('none');
      }
      return next;
    });
  };

  const handleOpenPanel = (panel: ActivePanel) => {
    setGroupMenuOpen(false);
    if (panel !== 'none' && panel !== 'stats') {
      setDockExpanded(true);
    }
    setActivePanel(panel);
  };

  const handleTogglePin = async () => {
    if (!window.flipClockAPI) {
      setAlwaysOnTop((v) => !v);
      return;
    }
    const next = await window.flipClockAPI.toggleAlwaysOnTop();
    setAlwaysOnTop(next);
  };

  const phaseLabel = getPhaseLabel(engine.activePreset.mode, engine.phase);
  const statusText =
    engine.activePreset.mode === 'pomodoro'
      ? `${engine.activePreset.name} · ${phaseLabel} ${engine.cycleCount}/${engine.activePreset.cyclesBeforeLongBreak}`
      : engine.activePreset.name;

  const isDrawerOpen =
    activePanel === 'presets' || activePanel === 'ambient' || activePanel === 'themes';

  return (
    <div className="app-viewport">
      <div
        className="liquid-shell"
        data-tint={engine.settings.glassTint}
        data-perf={performanceMode}
        data-idle={isWindowIdle ? 'true' : 'false'}
        data-platform={desktop ? 'desktop' : nativeMobile ? 'mobile' : 'web'}
      >
        {/* Organic refracted liquid light background layers */}
        <div className="liquid-ambient" aria-hidden="true">
          <div className="ambient-orb ambient-orb--1" />
          <div className="ambient-orb ambient-orb--2" />
          <div className="ambient-orb ambient-orb--3" />
        </div>
        <div className="liquid-sheen" aria-hidden="true" />

        {/* Minimal top status, quick group switcher & window controls */}
        <header className="window-bar">
          <div className="top-left-pills">
            <button
              type="button"
              className={`status-glass-pill ${engine.isRunning ? 'is-live' : ''}`}
              onClick={() => handleOpenPanel(activePanel === 'presets' ? 'none' : 'presets')}
              title="Trocar modo ou preset"
            >
              <span className={`status-dot status-dot--${engine.phase}`} />
              <span>{statusText}</span>
            </button>

            <div className="group-switcher-wrap" ref={groupMenuRef}>
              <button
                type="button"
                className={`group-glass-pill ${groupMenuOpen ? 'is-open' : ''}`}
                onClick={() => setGroupMenuOpen((v) => !v)}
                title="Trocar grupo do cronômetro"
              >
                <span
                  className="group-dot"
                  style={{ background: engine.activeGroup.color }}
                />
                <span>{engine.activeGroup.name}</span>
                <ChevronDown size={12} className="group-chevron" />
              </button>

              {groupMenuOpen && (
                <div className="group-popover" role="menu">
                  {engine.groups.map((g) => {
                    const selected = g.id === engine.activeGroup.id;
                    return (
                      <button
                        key={g.id}
                        type="button"
                        className={`group-popover-item ${selected ? 'is-selected' : ''}`}
                        onClick={() => {
                          engine.selectGroup(g.id);
                          setGroupMenuOpen(false);
                        }}
                      >
                        <span className="group-dot" style={{ background: g.color }} />
                        <span className="group-popover-name">{g.name}</span>
                        {selected && <Check size={12} />}
                      </button>
                    );
                  })}
                  <div className="group-popover-sep" />
                  <button
                    type="button"
                    className="group-popover-item group-popover-item--action"
                    onClick={() => {
                      setGroupMenuOpen(false);
                      handleOpenPanel('stats');
                    }}
                  >
                    <Plus size={12} />
                    <span>Gerenciar grupos</span>
                  </button>
                </div>
              )}
            </div>

            {/* Optional subtle quick session note pill */}
            {noteEditing ? (
              <div className="quick-note-editor">
                <input
                  type="text"
                  className="quick-note-input"
                  placeholder="Nota da sessão..."
                  maxLength={80}
                  value={engine.sessionNote}
                  onChange={(e) => engine.setSessionNote(e.target.value)}
                  onBlur={() => setNoteEditing(false)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter' || e.key === 'Escape') {
                      setNoteEditing(false);
                    }
                  }}
                  autoFocus
                />
              </div>
            ) : engine.sessionNote.trim() ? (
              <div className="quick-note-pill">
                <button
                  type="button"
                  className="quick-note-pill-text"
                  onClick={() => setNoteEditing(true)}
                  title="Editar nota da sessão"
                >
                  <Pencil size={10} />
                  <span>{engine.sessionNote}</span>
                </button>
                <button
                  type="button"
                  className="quick-note-clear"
                  onClick={() => engine.setSessionNote('')}
                  title="Limpar nota"
                  aria-label="Limpar nota"
                >
                  <X size={10} />
                </button>
              </div>
            ) : (
              <button
                type="button"
                className="win-glass-btn quick-note-trigger"
                onClick={() => setNoteEditing(true)}
                title="Adicionar nota rápida à sessão"
                aria-label="Adicionar nota à sessão"
              >
                <Pencil size={11} />
              </button>
            )}
          </div>

          <div className="window-controls">
            {desktop ? (
              <>
                <button
                  type="button"
                  className={`win-glass-btn ${alwaysOnTop ? 'is-pinned' : ''}`}
                  onClick={handleTogglePin}
                  title={alwaysOnTop ? 'Desafixar do topo' : 'Manter sempre no topo'}
                  aria-label="Sempre no topo"
                >
                  {alwaysOnTop ? <Pin size={13} /> : <PinOff size={13} />}
                </button>

                <button
                  type="button"
                  className="win-glass-btn"
                  onClick={() => window.flipClockAPI?.minimize()}
                  title="Minimizar"
                  aria-label="Minimizar"
                >
                  <Minus size={13} />
                </button>

                <button
                  type="button"
                  className="win-glass-btn win-glass-btn--close"
                  onClick={() => window.flipClockAPI?.close()}
                  title="Fechar"
                  aria-label="Fechar"
                >
                  <X size={13} />
                </button>
              </>
            ) : (
              <button
                type="button"
                className={`win-glass-btn ${keepAwake ? 'is-pinned' : ''}`}
                onClick={handleToggleKeepAwake}
                title={keepAwake ? 'Tela sempre acesa (ativo)' : 'Permitir bloqueio de tela'}
                aria-label="Manter tela acesa"
              >
                {keepAwake ? <Sun size={13} /> : <Moon size={13} />}
              </button>
            )}
          </div>
        </header>

        {/* Liquid Glass Clock Stage */}
        <main
          className={`clock-main ${
            !isDrawerOpen ? 'clock-main--centered' : 'clock-main--with-drawer'
          }`}
        >
          <ThemeComponent
            digits={engine.digits}
            progress={engine.progress}
            isRunning={engine.isRunning}
            mode={engine.activePreset.mode}
            phase={engine.phase}
            cycleCount={engine.cycleCount}
            cyclesBeforeLongBreak={engine.activePreset.cyclesBeforeLongBreak}
            activePresetName={engine.activePreset.name}
            glassTint={engine.settings.glassTint}
            showSeconds={engine.settings.showSeconds}
            onToggleRun={engine.toggleRun}
          />

          <ControlDock
            expanded={dockExpanded}
            onToggleExpanded={handleToggleDock}
            isRunning={engine.isRunning}
            isAmbientActive={engine.isAmbientActive}
            mode={engine.activePreset.mode}
            activePanel={activePanel}
            onSelectPanel={handleOpenPanel}
            onToggleRun={engine.toggleRun}
            onReset={engine.resetTimer}
            onSkip={engine.skipPhase}
            soundEnabled={engine.settings.soundEnabled}
            onToggleSound={() =>
              engine.updateSettings({ soundEnabled: !engine.settings.soundEnabled })
            }
          />
        </main>

        {/* Compact Bottom Drawer (Modos / Ambiente / Cores) */}
        {isDrawerOpen && (
          <section className="glass-drawer" aria-label="Painel de controles">
            {activePanel === 'presets' && (
              <PresetsPanel
                presets={engine.presets}
                activePreset={engine.activePreset}
                phase={engine.phase}
                customTimerMinutes={engine.customTimerMinutes}
                autoStartNextPhase={engine.settings.autoStartNextPhase}
                onSelectPreset={engine.selectPreset}
                onSelectPhase={engine.selectPomodoroPhase}
                onUpdateCustomTimerMinutes={engine.updateCustomTimerMinutes}
                onAddCustomPreset={engine.addCustomPreset}
                onDeleteCustomPreset={engine.deleteCustomPreset}
                onToggleAutoStart={() =>
                  engine.updateSettings({
                    autoStartNextPhase: !engine.settings.autoStartNextPhase,
                  })
                }
              />
            )}

            {activePanel === 'ambient' && (
              <AmbientPanel
                settings={engine.settings}
                isAmbientActive={engine.isAmbientActive}
                onUpdateSettings={engine.updateSettings}
              />
            )}

            {activePanel === 'themes' && (
              <ThemesPanel
                settings={engine.settings}
                performanceMode={performanceMode}
                needsRestartForGpu={needsRestartForGpu}
                onUpdateSettings={engine.updateSettings}
                onChangePerformanceMode={handleChangePerformanceMode}
                onRelaunchApp={handleRelaunchApp}
              />
            )}
          </section>
        )}

        {/* Full-Window Liquid Glass Statistics & Groups Overlay (lazy-loaded on demand) */}
        {activePanel === 'stats' && (
          <Suspense fallback={null}>
            <StatsOverlay
              groups={engine.groups}
              activeGroupId={engine.activeGroup.id}
              sessions={engine.liveSessions}
              syncInfo={engine.syncInfo}
              syncing={engine.syncing}
              syncError={engine.syncError}
              onClose={() => setActivePanel('none')}
              onSelectActiveGroup={engine.selectGroup}
              onAddGroup={engine.addGroup}
              onUpdateGroup={engine.updateGroup}
              onDeleteGroup={engine.deleteGroup}
              onDeleteSession={engine.deleteSession}
              onUpdateSessionNote={engine.updateSessionNote}
              onConnectSync={engine.connectGitHubSync}
              onSyncNow={engine.syncNow}
              onToggleAutoSync={engine.toggleAutoSync}
              onDisconnectSync={engine.disconnectGitHubSync}
              onBuildBackupPayload={engine.buildPersistedPayload}
              onImportBackup={engine.importBackupState}
            />
          </Suspense>
        )}
      </div>
    </div>
  );
};

export default App;
