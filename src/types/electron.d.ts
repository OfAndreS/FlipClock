import type { PerformanceMode } from './app';

export interface PerformanceInfo {
  mode: PerformanceMode;
  bootMode: PerformanceMode;
  hardwareAccelerationDisabled: boolean;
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

export interface FlipClockDesktopAPI {
  minimize: () => Promise<void>;
  close: () => Promise<void>;
  relaunch: () => Promise<void>;
  toggleAlwaysOnTop: () => Promise<boolean>;
  getAlwaysOnTop: () => Promise<boolean>;
  getPerformanceInfo: () => Promise<PerformanceInfo>;
  setPerformanceMode: (mode: PerformanceMode) => Promise<PerformanceInfo>;
  setPanelOpen: (isOpen: boolean) => Promise<void>;
  loadState: () => Promise<unknown | null>;
  saveState: (data: unknown) => Promise<boolean>;
  notify: (title: string, body: string) => Promise<void>;
  getSyncConfig: () => Promise<SyncStatusInfo>;
  saveSyncConfig: (patch: {
    token?: string;
    gistId?: string | null;
    autoSync?: boolean;
  }) => Promise<SyncStatusInfo>;
  clearSyncConfig: () => Promise<SyncStatusInfo>;
  runSync: (localState: unknown) => Promise<SyncRunResult>;
  saveTextFile: (payload: {
    defaultName: string;
    content: string;
    filters: Array<{ name: string; extensions: string[] }>;
  }) => Promise<{ saved: boolean; filePath?: string }>;
  importJsonFile: () => Promise<{ ok: boolean; data?: unknown; error?: string }>;
  isDesktop: true;
}

declare global {
  interface Window {
    flipClockAPI?: FlipClockDesktopAPI;
  }
}
