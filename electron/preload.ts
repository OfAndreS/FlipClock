import { contextBridge, ipcRenderer } from 'electron';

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

export type PerformanceMode = 'full' | 'balanced' | 'ultra';

export interface PerformanceInfo {
  mode: PerformanceMode;
  bootMode: PerformanceMode;
  hardwareAccelerationDisabled: boolean;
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

const api: FlipClockDesktopAPI = {
  minimize: () => ipcRenderer.invoke('window:minimize'),
  close: () => ipcRenderer.invoke('window:close'),
  relaunch: () => ipcRenderer.invoke('app:relaunch'),
  toggleAlwaysOnTop: () => ipcRenderer.invoke('window:toggleAlwaysOnTop'),
  getAlwaysOnTop: () => ipcRenderer.invoke('window:getAlwaysOnTop'),
  getPerformanceInfo: () => ipcRenderer.invoke('perf:get'),
  setPerformanceMode: (mode) => ipcRenderer.invoke('perf:set', mode),
  setPanelOpen: (isOpen: boolean) => ipcRenderer.invoke('window:setPanelOpen', isOpen),
  loadState: () => ipcRenderer.invoke('storage:load'),
  saveState: (data: unknown) => ipcRenderer.invoke('storage:save', data),
  notify: (title: string, body: string) => ipcRenderer.invoke('notify:show', { title, body }),
  getSyncConfig: () => ipcRenderer.invoke('sync:getConfig'),
  saveSyncConfig: (patch) => ipcRenderer.invoke('sync:saveConfig', patch),
  clearSyncConfig: () => ipcRenderer.invoke('sync:clearConfig'),
  runSync: (localState) => ipcRenderer.invoke('sync:run', localState),
  saveTextFile: (payload) => ipcRenderer.invoke('file:saveText', payload),
  importJsonFile: () => ipcRenderer.invoke('file:importJson'),
  isDesktop: true,
};

contextBridge.exposeInMainWorld('flipClockAPI', api);
