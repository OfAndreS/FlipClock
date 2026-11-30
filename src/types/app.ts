export type TimerMode = 'pomodoro' | 'timer' | 'stopwatch';

export type PomodoroPhase = 'focus' | 'shortBreak' | 'longBreak';

export type GlassTint =
  | 'obsidian'
  | 'aurora'
  | 'frost'
  | 'amber'
  | 'amethyst'
  | 'rose'
  | 'emerald'
  | 'graphite';

export type AmbientPreset = 'off' | 'brown' | 'rain' | 'pink' | 'ocean';

export type ActivePanel = 'none' | 'presets' | 'ambient' | 'stats' | 'themes';

export type StatsPeriod = 'today' | '7d' | '30d' | '1y';

export type PerformanceMode = 'full' | 'balanced' | 'ultra';

export interface FocusGroup {
  id: string;
  name: string;
  color: string;
}

export interface FocusSession {
  id: string;
  groupId: string;
  mode: TimerMode;
  startedAt: number;
  endedAt: number;
  durationSeconds: number;
  dateKey: string;
  completedCycle: boolean;
  note?: string;
}

export interface ActiveSessionDraft {
  groupId: string;
  mode: TimerMode;
  startedAt: number;
  elapsedSeconds: number;
  note?: string;
}

export interface PresetConfig {
  id: string;
  name: string;
  description: string;
  mode: TimerMode;
  focusMinutes: number;
  shortBreakMinutes: number;
  longBreakMinutes: number;
  cyclesBeforeLongBreak: number;
  builtIn?: boolean;
}

export interface DailyFocusEntry {
  focusedSeconds: number;
  completedCycles: number;
}

export interface AppSettings {
  soundEnabled: boolean;
  flipSoundEnabled: boolean;
  showSeconds: boolean;
  autoStartNextPhase: boolean;
  themeId: string;
  glassTint: GlassTint;
  ambientPreset: AmbientPreset;
  ambientVolume: number;
  ambientOnlyWhileFocus: boolean;
}

export interface PersistedState {
  presets: PresetConfig[];
  activePresetId: string;
  customTimerMinutes: number;
  groups: FocusGroup[];
  activeGroupId: string;
  sessions: FocusSession[];
  deletedSessionIds?: string[];
  deletedGroupIds?: string[];
  updatedAt?: number;
  settings: AppSettings;
  // Legacy fields for seamless migration
  dailyHistory?: Record<string, DailyFocusEntry>;
  totalFocusedSecondsToday?: number;
  lastSessionDate?: string;
}

export interface FormattedDigits {
  hours: [string, string];
  minutes: [string, string];
  seconds?: [string, string];
}

export interface SyncStatusInfo {
  connected: boolean;
  maskedToken: string;
  gistId: string | null;
  autoSync: boolean;
  lastSyncedAt: number | null;
}

export interface SyncRunResult {
  ok: boolean;
  mergedState?: unknown;
  gistId?: string | null;
  lastSyncedAt?: number;
  error?: string;
}

export interface ThemeRenderProps {
  digits: FormattedDigits;
  progress: number;
  isRunning: boolean;
  mode: TimerMode;
  phase: PomodoroPhase;
  cycleCount: number;
  cyclesBeforeLongBreak: number;
  activePresetName: string;
  glassTint: GlassTint;
  showSeconds: boolean;
  onToggleRun: () => void;
}
