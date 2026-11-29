import { AppSettings, FocusGroup, PresetConfig } from '../types/app';

export const GROUP_COLOR_PALETTE: string[] = [
  '#63a8ff', // Sapphire
  '#a77dff', // Amethyst
  '#4ee0a6', // Emerald
  '#f5a958', // Amber
  '#f47ca0', // Rose
  '#4bd5e6', // Cyan
  '#f27457', // Coral
  '#b4c0d4', // Silver
];

export const DEFAULT_GROUPS: FocusGroup[] = [
  { id: 'group-work', name: 'Trabalho', color: '#63a8ff' },
  { id: 'group-study', name: 'Estudando', color: '#a77dff' },
  { id: 'group-personal', name: 'Pessoal', color: '#4ee0a6' },
  { id: 'group-reading', name: 'Leitura', color: '#f5a958' },
];

export const BUILT_IN_PRESETS: PresetConfig[] = [
  {
    id: 'pomodoro-classic',
    name: 'Pomodoro',
    description: '25 · 5 · 15 min',
    mode: 'pomodoro',
    focusMinutes: 25,
    shortBreakMinutes: 5,
    longBreakMinutes: 15,
    cyclesBeforeLongBreak: 4,
    builtIn: true,
  },
  {
    id: 'deep-work',
    name: 'Deep Work',
    description: '50 · 10 · 20 min',
    mode: 'pomodoro',
    focusMinutes: 50,
    shortBreakMinutes: 10,
    longBreakMinutes: 20,
    cyclesBeforeLongBreak: 2,
    builtIn: true,
  },
  {
    id: 'quick-sprint',
    name: 'Sprint',
    description: '15 · 3 · 10 min',
    mode: 'pomodoro',
    focusMinutes: 15,
    shortBreakMinutes: 3,
    longBreakMinutes: 10,
    cyclesBeforeLongBreak: 4,
    builtIn: true,
  },
  {
    id: 'custom-timer',
    name: 'Timer',
    description: 'Personalizado',
    mode: 'timer',
    focusMinutes: 10,
    shortBreakMinutes: 0,
    longBreakMinutes: 0,
    cyclesBeforeLongBreak: 1,
    builtIn: true,
  },
  {
    id: 'stopwatch',
    name: 'Cronômetro',
    description: 'Progressivo',
    mode: 'stopwatch',
    focusMinutes: 0,
    shortBreakMinutes: 0,
    longBreakMinutes: 0,
    cyclesBeforeLongBreak: 1,
    builtIn: true,
  },
];

export const DEFAULT_SETTINGS: AppSettings = {
  soundEnabled: true,
  flipSoundEnabled: true,
  showSeconds: false,
  autoStartNextPhase: false,
  themeId: 'liquid-glass',
  glassTint: 'obsidian',
  ambientPreset: 'off',
  ambientVolume: 0.4,
  ambientOnlyWhileFocus: true,
};
