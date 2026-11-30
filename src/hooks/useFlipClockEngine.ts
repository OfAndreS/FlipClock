import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { ambientEngine } from '../audio/ambientEngine';
import { soundEngine } from '../audio/soundEngine';
import { BUILT_IN_PRESETS, DEFAULT_GROUPS, DEFAULT_SETTINGS } from '../data/defaults';
import {
  cancelScheduledPhaseNotification,
  clearSyncConfig,
  getSyncConfig,
  isNativeMobile,
  loadPersistedState,
  notifyNow,
  runSync,
  savePersistedState,
  saveSyncConfig,
  schedulePhaseNotification,
  subscribeAppResume,
} from '../platform';
import {
  ActiveSessionDraft,
  AppSettings,
  FocusGroup,
  FocusSession,
  FormattedDigits,
  PerformanceMode,
  PersistedState,
  PomodoroPhase,
  PresetConfig,
  SyncStatusInfo,
} from '../types/app';

const MIN_COMMIT_SECONDS = 5;

export function getDateKey(date: Date = new Date()): string {
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`;
}

function sanitizeSessions(sessions: FocusSession[]): FocusSession[] {
  return sessions
    .filter(
      (s) =>
        s &&
        typeof s.id === 'string' &&
        typeof s.durationSeconds === 'number' &&
        s.durationSeconds > 0 &&
        typeof s.dateKey === 'string'
    )
    .sort((a, b) => (b.endedAt || 0) - (a.endedAt || 0));
}

export function formatDurationShort(totalSeconds: number): string {
  const safe = Math.max(0, Math.floor(totalSeconds));
  if (safe > 0 && safe < 60) {
    return `${safe}s`;
  }
  const mins = Math.floor(safe / 60);
  const hrs = Math.floor(mins / 60);
  const remMins = mins % 60;
  if (hrs > 0) {
    return `${hrs}h ${String(remMins).padStart(2, '0')}m`;
  }
  return `${remMins}m`;
}

export function toFormattedDigits(
  totalSeconds: number,
  showSeconds: boolean,
  isCountdown: boolean
): FormattedDigits {
  const safe = Math.max(0, Math.floor(totalSeconds));

  if (showSeconds) {
    const hrs = Math.min(99, Math.floor(safe / 3600));
    const mins = Math.floor((safe % 3600) / 60);
    const secs = safe % 60;

    const hrStr = String(hrs).padStart(2, '0');
    const minStr = String(mins).padStart(2, '0');
    const secStr = String(secs).padStart(2, '0');

    return {
      hours: [hrStr[0], hrStr[1]],
      minutes: [minStr[0], minStr[1]],
      seconds: [secStr[0], secStr[1]],
    };
  }

  const totalMinutes = isCountdown ? Math.ceil(safe / 60) : Math.floor(safe / 60);
  const hrs = Math.min(99, Math.floor(totalMinutes / 60));
  const mins = totalMinutes % 60;

  const hrStr = String(hrs).padStart(2, '0');
  const minStr = String(mins).padStart(2, '0');

  return {
    hours: [hrStr[0], hrStr[1]],
    minutes: [minStr[0], minStr[1]],
  };
}

function getPhaseDurationSeconds(
  preset: PresetConfig,
  phase: PomodoroPhase,
  customTimerMinutes: number
): number {
  if (preset.mode === 'stopwatch') return 0;
  if (preset.mode === 'timer') {
    const mins = preset.id === 'custom-timer' ? customTimerMinutes : preset.focusMinutes;
    return Math.max(1, mins) * 60;
  }
  if (phase === 'shortBreak') return Math.max(1, preset.shortBreakMinutes) * 60;
  if (phase === 'longBreak') return Math.max(1, preset.longBreakMinutes) * 60;
  return Math.max(1, preset.focusMinutes) * 60;
}

export function getPhaseLabel(mode: PresetConfig['mode'], phase: PomodoroPhase): string {
  if (mode === 'stopwatch') return 'Cronômetro';
  if (mode === 'timer') return 'Timer';
  if (phase === 'shortBreak') return 'Pausa Curta';
  if (phase === 'longBreak') return 'Pausa Longa';
  return 'Foco';
}

export function useFlipClockEngine(performanceMode: PerformanceMode = 'balanced') {
  const [hydrated, setHydrated] = useState(false);
  const [presets, setPresets] = useState<PresetConfig[]>(BUILT_IN_PRESETS);
  const [activePresetId, setActivePresetId] = useState<string>(BUILT_IN_PRESETS[0].id);
  const [customTimerMinutes, setCustomTimerMinutes] = useState<number>(10);
  const [groups, setGroups] = useState<FocusGroup[]>(DEFAULT_GROUPS);
  const [activeGroupId, setActiveGroupId] = useState<string>(DEFAULT_GROUPS[0].id);
  const [sessions, setSessions] = useState<FocusSession[]>([]);
  const [deletedSessionIds, setDeletedSessionIds] = useState<string[]>([]);
  const [deletedGroupIds, setDeletedGroupIds] = useState<string[]>([]);
  const [updatedAt, setUpdatedAt] = useState<number>(Date.now());
  const [sessionNote, setSessionNote] = useState<string>('');
  const [activeSessionDraft, setActiveSessionDraft] = useState<ActiveSessionDraft | null>(null);
  const [settings, setSettings] = useState<AppSettings>(DEFAULT_SETTINGS);

  const [phase, setPhase] = useState<PomodoroPhase>('focus');
  const [cycleCount, setCycleCount] = useState<number>(1);
  const [isRunning, setIsRunning] = useState<boolean>(false);
  const [displaySeconds, setDisplaySeconds] = useState<number>(25 * 60);

  // Cloud Sync (GitHub Gist) state
  const [syncInfo, setSyncInfo] = useState<SyncStatusInfo>({
    connected: false,
    maskedToken: '',
    gistId: null,
    autoSync: true,
    lastSyncedAt: null,
  });
  const [syncing, setSyncing] = useState(false);
  const [syncError, setSyncError] = useState<string | null>(null);

  const activePreset = useMemo(
    () => presets.find((p) => p.id === activePresetId) ?? presets[0],
    [presets, activePresetId]
  );

  const activeGroup = useMemo(
    () => groups.find((g) => g.id === activeGroupId) ?? groups[0],
    [groups, activeGroupId]
  );

  const totalPhaseSeconds = useMemo(
    () => getPhaseDurationSeconds(activePreset, phase, customTimerMinutes),
    [activePreset, phase, customTimerMinutes]
  );

  const lastTickRef = useRef<number>(0);
  const fractionalAccRef = useRef<number>(0);
  const settingsRef = useRef(settings);
  settingsRef.current = settings;
  const activePresetRef = useRef(activePreset);
  activePresetRef.current = activePreset;
  const activeGroupIdRef = useRef(activeGroup.id);
  activeGroupIdRef.current = activeGroup.id;
  const phaseRef = useRef(phase);
  phaseRef.current = phase;
  const cycleCountRef = useRef(cycleCount);
  cycleCountRef.current = cycleCount;
  const customTimerMinutesRef = useRef(customTimerMinutes);
  customTimerMinutesRef.current = customTimerMinutes;
  const displaySecondsRef = useRef(displaySeconds);
  displaySecondsRef.current = displaySeconds;
  const draftRef = useRef<ActiveSessionDraft | null>(activeSessionDraft);
  draftRef.current = activeSessionDraft;
  const sessionNoteRef = useRef<string>(sessionNote);
  sessionNoteRef.current = sessionNote;
  const syncInFlightRef = useRef(false);
  const syncInfoRef = useRef(syncInfo);
  syncInfoRef.current = syncInfo;
  const initialAutoSyncDoneRef = useRef(false);

  const touchUpdatedAt = useCallback(() => {
    setUpdatedAt(Date.now());
  }, []);

  const buildPersistedPayload = useCallback((): PersistedState => {
    return {
      presets,
      activePresetId,
      customTimerMinutes,
      groups,
      activeGroupId,
      sessions,
      deletedSessionIds,
      deletedGroupIds,
      updatedAt,
      settings,
    };
  }, [
    presets,
    activePresetId,
    customTimerMinutes,
    groups,
    activeGroupId,
    sessions,
    deletedSessionIds,
    deletedGroupIds,
    updatedAt,
    settings,
  ]);

  const payloadRef = useRef<PersistedState>(buildPersistedPayload());
  payloadRef.current = buildPersistedPayload();

  const applyHydratedState = useCallback((saved: Partial<PersistedState>, resetDisplay: boolean) => {
    const customPresets = Array.isArray(saved.presets)
      ? saved.presets.filter((p) => !p.builtIn)
      : [];
    const mergedPresets = [...BUILT_IN_PRESETS, ...customPresets];
    setPresets(mergedPresets);

    const nextPresetId =
      saved.activePresetId && mergedPresets.some((p) => p.id === saved.activePresetId)
        ? saved.activePresetId
        : BUILT_IN_PRESETS[0].id;
    setActivePresetId(nextPresetId);

    const nextCustomMinutes =
      typeof saved.customTimerMinutes === 'number' && saved.customTimerMinutes >= 1
        ? Math.min(180, Math.round(saved.customTimerMinutes))
        : 10;
    setCustomTimerMinutes(nextCustomMinutes);

    const loadedGroups =
      Array.isArray(saved.groups) && saved.groups.length > 0
        ? saved.groups
        : DEFAULT_GROUPS;
    setGroups(loadedGroups);

    const nextGroupId =
      saved.activeGroupId && loadedGroups.some((g) => g.id === saved.activeGroupId)
        ? saved.activeGroupId
        : loadedGroups[0].id;
    setActiveGroupId(nextGroupId);

    let loadedSessions: FocusSession[] = Array.isArray(saved.sessions)
      ? sanitizeSessions(saved.sessions)
      : [];

    if (loadedSessions.length === 0 && saved.dailyHistory) {
      const migrated: FocusSession[] = [];
      for (const [dateKey, entry] of Object.entries(saved.dailyHistory)) {
        if (entry && entry.focusedSeconds >= MIN_COMMIT_SECONDS) {
          const midday = new Date(`${dateKey}T14:00:00`).getTime();
          migrated.push({
            id: `migrated-${dateKey}`,
            groupId: loadedGroups[0].id,
            mode: 'pomodoro',
            startedAt: midday - entry.focusedSeconds * 1000,
            endedAt: midday,
            durationSeconds: entry.focusedSeconds,
            dateKey,
            completedCycle: (entry.completedCycles || 0) > 0,
          });
        }
      }
      loadedSessions = sanitizeSessions(migrated);
    }
    setSessions(loadedSessions);

    if (Array.isArray(saved.deletedSessionIds)) {
      setDeletedSessionIds(saved.deletedSessionIds.slice(-1000));
    }
    if (Array.isArray(saved.deletedGroupIds)) {
      setDeletedGroupIds(saved.deletedGroupIds.slice(-200));
    }
    if (typeof saved.updatedAt === 'number') {
      setUpdatedAt(saved.updatedAt);
    }

    if (saved.settings) {
      setSettings({
        ...DEFAULT_SETTINGS,
        ...saved.settings,
        themeId: 'liquid-glass',
      });
    }

    if (resetDisplay) {
      const presetObj =
        mergedPresets.find((p) => p.id === nextPresetId) ?? BUILT_IN_PRESETS[0];
      setDisplaySeconds(getPhaseDurationSeconds(presetObj, 'focus', nextCustomMinutes));
    }
  }, []);

  const syncNow = useCallback(async (): Promise<boolean> => {
    if (syncInFlightRef.current) return false;
    syncInFlightRef.current = true;
    setSyncing(true);
    setSyncError(null);
    try {
      const res = await runSync(payloadRef.current);
      if (res.ok && res.mergedState && typeof res.mergedState === 'object') {
        applyHydratedState(res.mergedState as Partial<PersistedState>, false);
        setSyncInfo((prev) => ({
          ...prev,
          connected: true,
          gistId: res.gistId ?? prev.gistId,
          lastSyncedAt: res.lastSyncedAt ?? Date.now(),
        }));
        return true;
      }
      setSyncError(res.error ?? 'Não foi possível sincronizar.');
      return false;
    } catch {
      setSyncError('Erro de conexão ao sincronizar.');
      return false;
    } finally {
      syncInFlightRef.current = false;
      setSyncing(false);
    }
  }, [applyHydratedState]);

  const scheduleAutoSync = useCallback(() => {
    if (!syncInfoRef.current.connected || !syncInfoRef.current.autoSync) return;
    window.setTimeout(() => {
      syncNow().catch(() => {});
    }, 1200);
  }, [syncNow]);

  const commitActiveSession = useCallback(
    (completedCycle = false) => {
      const draft = draftRef.current;
      if (!draft) return;

      draftRef.current = null;
      setActiveSessionDraft(null);

      if (draft.elapsedSeconds < MIN_COMMIT_SECONDS) return;

      const now = Date.now();
      const cleanNote = (sessionNoteRef.current || draft.note || '').trim();
      const newSession: FocusSession = {
        id: `sess-${now}-${Math.random().toString(36).slice(2, 6)}`,
        groupId: draft.groupId,
        mode: draft.mode,
        startedAt: draft.startedAt,
        endedAt: now,
        durationSeconds: Math.floor(draft.elapsedSeconds),
        dateKey: getDateKey(new Date(draft.startedAt)),
        completedCycle,
        note: cleanNote || undefined,
      };

      setSessions((prev) => sanitizeSessions([newSession, ...prev]));
      touchUpdatedAt();
      scheduleAutoSync();
    },
    [touchUpdatedAt, scheduleAutoSync]
  );

  // Hydrate persisted state & sync config
  useEffect(() => {
    let cancelled = false;

    async function load() {
      const [raw, loadedSync] = await Promise.all([
        loadPersistedState().catch(() => null),
        getSyncConfig().catch(() => null),
      ]);

      if (!cancelled && loadedSync) {
        setSyncInfo(loadedSync);
      }

      if (!cancelled && raw && typeof raw === 'object') {
        applyHydratedState(raw as Partial<PersistedState>, true);
      }

      if (!cancelled) {
        setHydrated(true);
      }
    }

    load();
    return () => {
      cancelled = true;
    };
  }, [applyHydratedState]);

  // Auto-sync once right after hydration if connected
  useEffect(() => {
    if (!hydrated || initialAutoSyncDoneRef.current) return;
    initialAutoSyncDoneRef.current = true;
    if (syncInfo.connected && syncInfo.autoSync) {
      syncNow().catch(() => {});
    }
  }, [hydrated, syncInfo.connected, syncInfo.autoSync, syncNow]);

  // Debounced local persistence
  useEffect(() => {
    if (!hydrated) return;
    const payload = buildPersistedPayload();

    const timer = window.setTimeout(() => {
      savePersistedState(payload).catch(() => {});
    }, 350);

    return () => window.clearTimeout(timer);
  }, [hydrated, buildPersistedPayload]);

  // Flush active session before window closes
  useEffect(() => {
    const onBeforeUnload = () => {
      commitActiveSession(false);
    };
    window.addEventListener('beforeunload', onBeforeUnload);
    return () => window.removeEventListener('beforeunload', onBeforeUnload);
  }, [commitActiveSession]);

  // Synchronize procedural ambient soundscape
  const isAmbientActive = useMemo(() => {
    if (settings.ambientPreset === 'off') return false;
    if (!settings.ambientOnlyWhileFocus) return true;
    if (!isRunning) return false;
    if (activePreset.mode === 'pomodoro' && phase !== 'focus') return false;
    return true;
  }, [
    settings.ambientPreset,
    settings.ambientOnlyWhileFocus,
    isRunning,
    activePreset.mode,
    phase,
  ]);

  useEffect(() => {
    ambientEngine.sync(settings.ambientPreset, isAmbientActive, settings.ambientVolume);
  }, [settings.ambientPreset, isAmbientActive, settings.ambientVolume]);

  useEffect(() => {
    return () => {
      ambientEngine.stopImmediate();
    };
  }, []);

  const getPhaseCompleteNotification = useCallback(
    (preset: PresetConfig, currentPhase: PomodoroPhase, currentCycle: number) => {
      if (preset.mode === 'pomodoro') {
        let nextPhase: PomodoroPhase = 'focus';
        if (currentPhase === 'focus') {
          nextPhase = currentCycle >= preset.cyclesBeforeLongBreak ? 'longBreak' : 'shortBreak';
        }
        return {
          title: `${preset.name} — ${getPhaseLabel('pomodoro', currentPhase)} concluído!`,
          body: `Próxima etapa: ${getPhaseLabel('pomodoro', nextPhase)}.`,
        };
      }
      return {
        title: `${preset.name} finalizado!`,
        body: 'O tempo configurado chegou a 00:00.',
      };
    },
    []
  );

  const handlePhaseComplete = useCallback(
    (alreadyNotifiedInBackground = false) => {
      const preset = activePresetRef.current;
      const currentPhase = phaseRef.current;
      const currentCycle = cycleCountRef.current;

      cancelScheduledPhaseNotification().catch(() => {});

      if (settingsRef.current.soundEnabled && !alreadyNotifiedInBackground) {
        soundEngine.playPhaseComplete();
      }

      const notif = getPhaseCompleteNotification(preset, currentPhase, currentCycle);

      if (preset.mode === 'pomodoro') {
        if (currentPhase === 'focus') {
          commitActiveSession(true);
        }

        let nextPhase: PomodoroPhase = 'focus';
        let nextCycle = currentCycle;

        if (currentPhase === 'focus') {
          if (currentCycle >= preset.cyclesBeforeLongBreak) {
            nextPhase = 'longBreak';
          } else {
            nextPhase = 'shortBreak';
          }
        } else {
          nextPhase = 'focus';
          nextCycle = currentPhase === 'longBreak' ? 1 : currentCycle + 1;
        }

        if (!alreadyNotifiedInBackground) {
          notifyNow(notif.title, notif.body).catch(() => {});
        }

        const nextDuration = getPhaseDurationSeconds(
          preset,
          nextPhase,
          customTimerMinutesRef.current
        );
        setPhase(nextPhase);
        setCycleCount(nextCycle);
        displaySecondsRef.current = nextDuration;
        setDisplaySeconds(nextDuration);
        if (!settingsRef.current.autoStartNextPhase) {
          setIsRunning(false);
        }
      } else {
        commitActiveSession(true);
        if (!alreadyNotifiedInBackground) {
          notifyNow(notif.title, notif.body).catch(() => {});
        }
        setIsRunning(false);
      }
    },
    [commitActiveSession, getPhaseCompleteNotification]
  );

  // Accurate main timer loop (wall-clock resilient for mobile backgrounding)
  useEffect(() => {
    if (!isRunning) {
      cancelScheduledPhaseNotification().catch(() => {});
      return;
    }

    lastTickRef.current = Date.now();
    fractionalAccRef.current = 0;

    // Schedule native mobile notification so alerts still fire while locked/backgrounded
    if (isNativeMobile() && activePresetRef.current.mode !== 'stopwatch') {
      const remainingSec = displaySecondsRef.current;
      if (remainingSec > 0) {
        const notif = getPhaseCompleteNotification(
          activePresetRef.current,
          phaseRef.current,
          cycleCountRef.current
        );
        schedulePhaseNotification(notif.title, notif.body, Date.now() + remainingSec * 1000).catch(
          () => {}
        );
      }
    }

    const tickIntervalMs =
      performanceMode === 'ultra' ? 1000 : performanceMode === 'balanced' ? 500 : 200;

    const reconcileTick = () => {
      const now = Date.now();
      const deltaSec = Math.max(0, (now - lastTickRef.current) / 1000);
      lastTickRef.current = now;
      fractionalAccRef.current += deltaSec;

      const wholeSeconds = Math.floor(fractionalAccRef.current);
      if (wholeSeconds <= 0) return;
      fractionalAccRef.current -= wholeSeconds;

      const preset = activePresetRef.current;
      const isCountdown = preset.mode !== 'stopwatch';
      const prevDisplay = displaySecondsRef.current;
      const creditedSeconds = isCountdown
        ? Math.min(wholeSeconds, prevDisplay)
        : wholeSeconds;
      const isFocusOrTracking =
        preset.mode !== 'pomodoro' || phaseRef.current === 'focus';

      if (isFocusOrTracking && creditedSeconds > 0) {
        const cleanNote = sessionNoteRef.current.trim() || undefined;
        setActiveSessionDraft((prev) => {
          if (!prev || prev.groupId !== activeGroupIdRef.current || prev.mode !== preset.mode) {
            return {
              groupId: activeGroupIdRef.current,
              mode: preset.mode,
              startedAt: now - creditedSeconds * 1000,
              elapsedSeconds: creditedSeconds,
              note: cleanNote,
            };
          }
          return {
            ...prev,
            elapsedSeconds: prev.elapsedSeconds + creditedSeconds,
            note: cleanNote,
          };
        });
      }

      const playFlipIfEnabled = (prevSec: number, nextSec: number, countdown: boolean) => {
        if (!settingsRef.current.soundEnabled || !settingsRef.current.flipSoundEnabled) {
          return;
        }
        if (wholeSeconds > 3) return;
        if (settingsRef.current.showSeconds) {
          soundEngine.playFlipTick();
        } else {
          const prevMin = countdown ? Math.ceil(prevSec / 60) : Math.floor(prevSec / 60);
          const nextMin = countdown ? Math.ceil(nextSec / 60) : Math.floor(nextSec / 60);
          if (prevMin !== nextMin) {
            soundEngine.playFlipTick();
          }
        }
      };

      if (!isCountdown) {
        const next = prevDisplay + wholeSeconds;
        displaySecondsRef.current = next;
        setDisplaySeconds(next);
        playFlipIfEnabled(prevDisplay, next, false);
      } else {
        const next = Math.max(0, prevDisplay - wholeSeconds);
        const overshootSec = wholeSeconds - prevDisplay;
        displaySecondsRef.current = next;
        setDisplaySeconds(next);
        playFlipIfEnabled(prevDisplay, next, true);
        if (prevDisplay > 0 && next <= 0) {
          const notifiedInBg = isNativeMobile() && overshootSec > 2;
          window.setTimeout(() => handlePhaseComplete(notifiedInBg), 0);
        }
      }
    };

    const interval = window.setInterval(reconcileTick, tickIntervalMs);
    const unsubResume = subscribeAppResume(reconcileTick);

    return () => {
      window.clearInterval(interval);
      unsubResume();
      cancelScheduledPhaseNotification().catch(() => {});
    };
  }, [
    isRunning,
    activePreset.id,
    phase,
    cycleCount,
    handlePhaseComplete,
    getPhaseCompleteNotification,
    performanceMode,
  ]);

  const toggleRun = useCallback(() => {
    setIsRunning((prev) => {
      const next = !prev;
      if (!next) {
        commitActiveSession(false);
      }
      if (settingsRef.current.soundEnabled) {
        soundEngine.playGlassTap(next);
      }
      if (next && activePresetRef.current.mode !== 'stopwatch') {
        setDisplaySeconds((curr) =>
          curr <= 0
            ? getPhaseDurationSeconds(
                activePresetRef.current,
                phaseRef.current,
                customTimerMinutesRef.current
              )
            : curr
        );
      }
      return next;
    });
  }, [commitActiveSession]);

  const resetTimer = useCallback(() => {
    commitActiveSession(false);
    setIsRunning(false);
    setDisplaySeconds(
      getPhaseDurationSeconds(activePreset, phase, customTimerMinutes)
    );
    if (settingsRef.current.soundEnabled) {
      soundEngine.playGlassTap(false);
    }
  }, [activePreset, phase, customTimerMinutes, commitActiveSession]);

  const skipPhase = useCallback(() => {
    commitActiveSession(false);
    if (activePreset.mode !== 'pomodoro') {
      resetTimer();
      return;
    }
    let nextPhase: PomodoroPhase = 'focus';
    let nextCycle = cycleCount;

    if (phase === 'focus') {
      nextPhase = cycleCount >= activePreset.cyclesBeforeLongBreak ? 'longBreak' : 'shortBreak';
    } else {
      nextPhase = 'focus';
      nextCycle = phase === 'longBreak' ? 1 : cycleCount + 1;
    }

    setIsRunning(false);
    setPhase(nextPhase);
    setCycleCount(nextCycle);
    setDisplaySeconds(getPhaseDurationSeconds(activePreset, nextPhase, customTimerMinutes));
    if (settingsRef.current.soundEnabled) {
      soundEngine.playFlipTick();
    }
  }, [activePreset, cycleCount, phase, customTimerMinutes, resetTimer, commitActiveSession]);

  const selectPreset = useCallback(
    (presetId: string) => {
      const target = presets.find((p) => p.id === presetId);
      if (!target) return;
      commitActiveSession(false);
      setIsRunning(false);
      setActivePresetId(presetId);
      setPhase('focus');
      setCycleCount(1);
      setDisplaySeconds(getPhaseDurationSeconds(target, 'focus', customTimerMinutes));
      touchUpdatedAt();
      if (settingsRef.current.soundEnabled) {
        soundEngine.playFlipTick();
      }
    },
    [presets, customTimerMinutes, commitActiveSession, touchUpdatedAt]
  );

  const selectPomodoroPhase = useCallback(
    (nextPhase: PomodoroPhase) => {
      if (activePreset.mode !== 'pomodoro') return;
      commitActiveSession(false);
      setIsRunning(false);
      setPhase(nextPhase);
      setDisplaySeconds(getPhaseDurationSeconds(activePreset, nextPhase, customTimerMinutes));
    },
    [activePreset, customTimerMinutes, commitActiveSession]
  );

  const updateCustomTimerMinutes = useCallback(
    (minutes: number) => {
      const clamped = Math.max(1, Math.min(180, Math.round(minutes)));
      setCustomTimerMinutes(clamped);
      touchUpdatedAt();
      if (activePreset.id === 'custom-timer') {
        commitActiveSession(false);
        setIsRunning(false);
        setDisplaySeconds(clamped * 60);
      }
    },
    [activePreset.id, commitActiveSession, touchUpdatedAt]
  );

  const addCustomPreset = useCallback(
    (input: {
      name: string;
      mode: 'pomodoro' | 'timer';
      focusMinutes: number;
      shortBreakMinutes: number;
      longBreakMinutes: number;
      cyclesBeforeLongBreak: number;
    }) => {
      const cleanName = input.name.trim();
      if (!cleanName) return;
      commitActiveSession(false);
      const newPreset: PresetConfig = {
        id: `custom-${Date.now()}`,
        name: cleanName,
        mode: input.mode,
        focusMinutes: Math.max(1, Math.min(180, input.focusMinutes)),
        shortBreakMinutes: Math.max(1, Math.min(60, input.shortBreakMinutes)),
        longBreakMinutes: Math.max(1, Math.min(90, input.longBreakMinutes)),
        cyclesBeforeLongBreak: Math.max(1, Math.min(8, input.cyclesBeforeLongBreak)),
        description:
          input.mode === 'pomodoro'
            ? `${input.focusMinutes} · ${input.shortBreakMinutes} · ${input.longBreakMinutes} min`
            : `${input.focusMinutes} min`,
        builtIn: false,
      };
      setPresets((prev) => [...prev, newPreset]);
      setIsRunning(false);
      setActivePresetId(newPreset.id);
      setPhase('focus');
      setCycleCount(1);
      setDisplaySeconds(newPreset.focusMinutes * 60);
      touchUpdatedAt();
    },
    [commitActiveSession, touchUpdatedAt]
  );

  const deleteCustomPreset = useCallback(
    (presetId: string) => {
      setPresets((prev) => prev.filter((p) => p.id !== presetId || p.builtIn));
      touchUpdatedAt();
      if (activePresetId === presetId) {
        commitActiveSession(false);
        const fallback = BUILT_IN_PRESETS[0];
        setActivePresetId(fallback.id);
        setPhase('focus');
        setCycleCount(1);
        setIsRunning(false);
        setDisplaySeconds(fallback.focusMinutes * 60);
      }
    },
    [activePresetId, commitActiveSession, touchUpdatedAt]
  );

  // Group CRUD & switching
  const selectGroup = useCallback(
    (groupId: string) => {
      if (groupId === activeGroupIdRef.current) return;
      commitActiveSession(false);
      setActiveGroupId(groupId);
      touchUpdatedAt();
    },
    [commitActiveSession, touchUpdatedAt]
  );

  const addGroup = useCallback(
    (name: string, color: string) => {
      const clean = name.trim();
      if (!clean) return;
      const newGroup: FocusGroup = {
        id: `group-${Date.now()}-${Math.random().toString(36).slice(2, 5)}`,
        name: clean,
        color,
      };
      setGroups((prev) => [...prev, newGroup]);
      commitActiveSession(false);
      setActiveGroupId(newGroup.id);
      touchUpdatedAt();
      scheduleAutoSync();
    },
    [commitActiveSession, touchUpdatedAt, scheduleAutoSync]
  );

  const updateGroup = useCallback(
    (id: string, patch: Partial<Pick<FocusGroup, 'name' | 'color'>>) => {
      setGroups((prev) =>
        prev.map((g) =>
          g.id === id
            ? {
                ...g,
                name: patch.name !== undefined ? patch.name.trim() || g.name : g.name,
                color: patch.color ?? g.color,
              }
            : g
        )
      );
      touchUpdatedAt();
      scheduleAutoSync();
    },
    [touchUpdatedAt, scheduleAutoSync]
  );

  const deleteGroup = useCallback(
    (id: string) => {
      setGroups((prev) => {
        if (prev.length <= 1) return prev;
        const next = prev.filter((g) => g.id !== id);
        if (activeGroupIdRef.current === id && next[0]) {
          commitActiveSession(false);
          setActiveGroupId(next[0].id);
        }
        return next;
      });
      setDeletedGroupIds((prev) => [...prev.slice(-199), id]);
      touchUpdatedAt();
      scheduleAutoSync();
    },
    [commitActiveSession, touchUpdatedAt, scheduleAutoSync]
  );

  const deleteSession = useCallback(
    (sessionId: string) => {
      setSessions((prev) => prev.filter((s) => s.id !== sessionId));
      setDeletedSessionIds((prev) => [...prev.slice(-999), sessionId]);
      touchUpdatedAt();
      scheduleAutoSync();
    },
    [touchUpdatedAt, scheduleAutoSync]
  );

  const updateSessionNote = useCallback(
    (sessionId: string, note: string) => {
      const clean = note.trim();
      setSessions((prev) =>
        prev.map((s) =>
          s.id === sessionId ? { ...s, note: clean || undefined } : s
        )
      );
      touchUpdatedAt();
      scheduleAutoSync();
    },
    [touchUpdatedAt, scheduleAutoSync]
  );

  const updateSettings = useCallback(
    (patch: Partial<AppSettings>) => {
      setSettings((prev) => ({ ...prev, ...patch }));
      touchUpdatedAt();
    },
    [touchUpdatedAt]
  );

  // Sync config actions
  const connectGitHubSync = useCallback(
    async (token: string, gistId?: string): Promise<boolean> => {
      setSyncError(null);
      const updated = await saveSyncConfig({
        token,
        gistId: gistId?.trim() ? gistId.trim() : null,
      });
      setSyncInfo(updated);
      syncInfoRef.current = updated;
      return syncNow();
    },
    [syncNow]
  );

  const toggleAutoSync = useCallback(async (enabled: boolean) => {
    const updated = await saveSyncConfig({ autoSync: enabled });
    setSyncInfo(updated);
  }, []);

  const disconnectGitHubSync = useCallback(async () => {
    const cleared = await clearSyncConfig();
    setSyncInfo(cleared);
    setSyncError(null);
  }, []);

  const importBackupState = useCallback(
    (imported: Partial<PersistedState>) => {
      // Smart-merge imported backup sessions & groups into current local state
      const current = payloadRef.current;
      const sessionMap = new Map<string, FocusSession>();
      for (const s of Array.isArray(imported.sessions) ? imported.sessions : []) {
        if (s && s.id) sessionMap.set(s.id, s);
      }
      for (const s of current.sessions) {
        sessionMap.set(s.id, s);
      }

      const groupMap = new Map<string, FocusGroup>();
      for (const g of Array.isArray(imported.groups) ? imported.groups : []) {
        if (g && g.id) groupMap.set(g.id, g);
      }
      for (const g of current.groups) {
        groupMap.set(g.id, g);
      }

      setGroups(Array.from(groupMap.values()));
      setSessions(sanitizeSessions(Array.from(sessionMap.values())));
      touchUpdatedAt();
      scheduleAutoSync();
    },
    [touchUpdatedAt, scheduleAutoSync]
  );

  // Combined live sessions list (includes in-progress draft if running)
  const liveSessions = useMemo<FocusSession[]>(() => {
    if (!activeSessionDraft || activeSessionDraft.elapsedSeconds < 1) {
      return sessions;
    }
    const now = Date.now();
    const liveEntry: FocusSession = {
      id: 'live-draft',
      groupId: activeSessionDraft.groupId,
      mode: activeSessionDraft.mode,
      startedAt: activeSessionDraft.startedAt,
      endedAt: now,
      durationSeconds: activeSessionDraft.elapsedSeconds,
      dateKey: getDateKey(new Date(activeSessionDraft.startedAt)),
      completedCycle: false,
      note: sessionNote.trim() || activeSessionDraft.note,
    };
    return [liveEntry, ...sessions];
  }, [sessions, activeSessionDraft, sessionNote]);

  const progress = useMemo(() => {
    if (activePreset.mode === 'stopwatch') {
      return (displaySeconds % 60) / 60;
    }
    if (totalPhaseSeconds <= 0) return 0;
    return Math.min(1, Math.max(0, 1 - displaySeconds / totalPhaseSeconds));
  }, [activePreset.mode, displaySeconds, totalPhaseSeconds]);

  const isCountdown = activePreset.mode !== 'stopwatch';
  const digits = useMemo(
    () => toFormattedDigits(displaySeconds, settings.showSeconds, isCountdown),
    [displaySeconds, settings.showSeconds, isCountdown]
  );

  return {
    hydrated,
    presets,
    activePreset,
    customTimerMinutes,
    groups,
    activeGroup,
    sessions,
    liveSessions,
    sessionNote,
    settings,
    phase,
    cycleCount,
    isRunning,
    isAmbientActive,
    displaySeconds,
    digits,
    progress,
    syncInfo,
    syncing,
    syncError,
    toggleRun,
    resetTimer,
    skipPhase,
    selectPreset,
    selectPomodoroPhase,
    updateCustomTimerMinutes,
    addCustomPreset,
    deleteCustomPreset,
    selectGroup,
    addGroup,
    updateGroup,
    deleteGroup,
    deleteSession,
    setSessionNote,
    updateSessionNote,
    updateSettings,
    connectGitHubSync,
    syncNow,
    toggleAutoSync,
    disconnectGitHubSync,
    buildPersistedPayload,
    importBackupState,
  };
}
