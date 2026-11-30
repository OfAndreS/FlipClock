import { app, BrowserWindow, dialog, ipcMain, Menu, Notification } from 'electron';
import * as fs from 'node:fs';
import * as path from 'node:path';

type PerformanceMode = 'full' | 'balanced' | 'ultra';

interface DevicePrefsFile {
  performanceMode: PerformanceMode;
}

function getDevicePrefsPath(): string {
  return path.join(app.getPath('userData'), 'flipclock-device-prefs.json');
}

function readDevicePrefs(): DevicePrefsFile {
  try {
    const filePath = getDevicePrefsPath();
    if (!fs.existsSync(filePath)) {
      return { performanceMode: 'balanced' };
    }
    const parsed = JSON.parse(fs.readFileSync(filePath, 'utf-8')) as Partial<DevicePrefsFile>;
    const mode = parsed.performanceMode;
    if (mode === 'full' || mode === 'balanced' || mode === 'ultra') {
      return { performanceMode: mode };
    }
    return { performanceMode: 'balanced' };
  } catch {
    return { performanceMode: 'balanced' };
  }
}

app.setName('FlipClock');

const initialDevicePrefs = readDevicePrefs();
const bootPerformanceMode: PerformanceMode = initialDevicePrefs.performanceMode;
let currentPerformanceMode: PerformanceMode = bootPerformanceMode;
const hardwareAccelerationDisabled = bootPerformanceMode === 'ultra';

// Memory & background efficiency switches (applied before app ready)
app.commandLine.appendSwitch('js-flags', '--max-old-space-size=96 --optimize-for-size');
app.commandLine.appendSwitch('disable-features', 'SpareRendererForSitePerProcess,MediaRouter');
app.commandLine.appendSwitch('disable-gpu-shader-disk-cache');

if (hardwareAccelerationDisabled) {
  app.disableHardwareAcceleration();
}

if (process.platform === 'linux') {
  app.commandLine.appendSwitch('gtk-version', '3');
  app.commandLine.appendSwitch('ozone-platform-hint', 'auto');
}

const DEFAULT_HEIGHT = 400;
const DEFAULT_WIDTH = 620;
const GIST_FILENAME = 'flipclock-sync.json';

interface SyncConfigFile {
  token: string;
  gistId: string | null;
  autoSync: boolean;
  lastSyncedAt: number | null;
}

interface SyncableState {
  presets?: Array<{ id: string; builtIn?: boolean } & Record<string, unknown>>;
  activePresetId?: string;
  customTimerMinutes?: number;
  groups?: Array<{ id: string; name: string; color: string }>;
  activeGroupId?: string;
  sessions?: Array<{ id: string; endedAt: number } & Record<string, unknown>>;
  deletedSessionIds?: string[];
  deletedGroupIds?: string[];
  settings?: Record<string, unknown>;
  updatedAt?: number;
}

let mainWindow: BrowserWindow | null = null;
let isAlwaysOnTop = false;

const isDev = Boolean(process.env.VITE_DEV_SERVER_URL) || !app.isPackaged;

function getStateFilePath(): string {
  return path.join(app.getPath('userData'), 'flipclock-state.json');
}

function getSyncConfigPath(): string {
  return path.join(app.getPath('userData'), 'flipclock-sync-config.json');
}

function getIconPath(): string {
  if (app.isPackaged) {
    return path.join(process.resourcesPath, 'assets', 'icon.png');
  }
  return path.join(__dirname, '..', 'assets', 'icon.png');
}

function writeJsonAtomic(filePath: string, data: unknown): void {
  const dir = path.dirname(filePath);
  if (!fs.existsSync(dir)) {
    fs.mkdirSync(dir, { recursive: true });
  }
  const tmpPath = `${filePath}.tmp`;
  fs.writeFileSync(tmpPath, JSON.stringify(data, null, 2), 'utf-8');
  fs.renameSync(tmpPath, filePath);
}

function readSyncConfig(): SyncConfigFile {
  try {
    const filePath = getSyncConfigPath();
    if (!fs.existsSync(filePath)) {
      return { token: '', gistId: null, autoSync: true, lastSyncedAt: null };
    }
    const parsed = JSON.parse(fs.readFileSync(filePath, 'utf-8')) as Partial<SyncConfigFile>;
    return {
      token: typeof parsed.token === 'string' ? parsed.token : '',
      gistId: typeof parsed.gistId === 'string' && parsed.gistId ? parsed.gistId : null,
      autoSync: parsed.autoSync !== false,
      lastSyncedAt: typeof parsed.lastSyncedAt === 'number' ? parsed.lastSyncedAt : null,
    };
  } catch {
    return { token: '', gistId: null, autoSync: true, lastSyncedAt: null };
  }
}

function maskToken(token: string): string {
  if (!token) return '';
  if (token.length <= 8) return '••••••••';
  return `${token.slice(0, 4)}••••${token.slice(-4)}`;
}

function mergeStates(local: SyncableState, remote: SyncableState | null): SyncableState {
  if (!remote || typeof remote !== 'object') {
    return { ...local, updatedAt: local.updatedAt ?? Date.now() };
  }

  const localTs = typeof local.updatedAt === 'number' ? local.updatedAt : 0;
  const remoteTs = typeof remote.updatedAt === 'number' ? remote.updatedAt : 0;
  const remoteNewer = remoteTs > localTs;

  const deletedSessionSet = new Set<string>([
    ...(Array.isArray(local.deletedSessionIds) ? local.deletedSessionIds : []),
    ...(Array.isArray(remote.deletedSessionIds) ? remote.deletedSessionIds : []),
  ]);

  const deletedGroupSet = new Set<string>([
    ...(Array.isArray(local.deletedGroupIds) ? local.deletedGroupIds : []),
    ...(Array.isArray(remote.deletedGroupIds) ? remote.deletedGroupIds : []),
  ]);

  // Merge sessions by ID (union minus tombstones)
  const sessionMap = new Map<string, { id: string; endedAt: number } & Record<string, unknown>>();
  for (const s of Array.isArray(remote.sessions) ? remote.sessions : []) {
    if (s && s.id && !deletedSessionSet.has(s.id)) sessionMap.set(s.id, s);
  }
  for (const s of Array.isArray(local.sessions) ? local.sessions : []) {
    if (s && s.id && !deletedSessionSet.has(s.id)) sessionMap.set(s.id, s);
  }
  const mergedSessions = Array.from(sessionMap.values()).sort(
    (a, b) => (b.endedAt || 0) - (a.endedAt || 0)
  );

  // Merge groups by ID (prefer newer side for renamed/recolored conflicts)
  const groupMap = new Map<string, { id: string; name: string; color: string }>();
  const primaryGroups = remoteNewer ? remote.groups : local.groups;
  const secondaryGroups = remoteNewer ? local.groups : remote.groups;
  for (const g of Array.isArray(secondaryGroups) ? secondaryGroups : []) {
    if (g && g.id && !deletedGroupSet.has(g.id)) groupMap.set(g.id, g);
  }
  for (const g of Array.isArray(primaryGroups) ? primaryGroups : []) {
    if (g && g.id && !deletedGroupSet.has(g.id)) groupMap.set(g.id, g);
  }
  const mergedGroups = Array.from(groupMap.values());

  // Merge custom presets by ID
  const presetMap = new Map<string, { id: string; builtIn?: boolean } & Record<string, unknown>>();
  for (const p of Array.isArray(remote.presets) ? remote.presets : []) {
    if (p && p.id) presetMap.set(p.id, p);
  }
  for (const p of Array.isArray(local.presets) ? local.presets : []) {
    if (p && p.id) presetMap.set(p.id, p);
  }

  return {
    presets: Array.from(presetMap.values()),
    activePresetId: remoteNewer ? remote.activePresetId ?? local.activePresetId : local.activePresetId,
    customTimerMinutes: remoteNewer
      ? remote.customTimerMinutes ?? local.customTimerMinutes
      : local.customTimerMinutes,
    groups: mergedGroups.length > 0 ? mergedGroups : local.groups,
    activeGroupId: remoteNewer ? remote.activeGroupId ?? local.activeGroupId : local.activeGroupId,
    sessions: mergedSessions,
    deletedSessionIds: Array.from(deletedSessionSet).slice(-1000),
    deletedGroupIds: Array.from(deletedGroupSet).slice(-200),
    settings: remoteNewer
      ? { ...(local.settings ?? {}), ...(remote.settings ?? {}) }
      : { ...(remote.settings ?? {}), ...(local.settings ?? {}) },
    updatedAt: Math.max(localTs, remoteTs, Date.now()),
  };
}

async function githubRequest(
  token: string,
  url: string,
  options: { method?: string; body?: string; contentType?: string } = {}
): Promise<Response> {
  const headers: Record<string, string> = {
    Accept: 'application/vnd.github+json',
    Authorization: `Bearer ${token}`,
    'User-Agent': 'FlipClock-Desktop/2.0',
    'X-GitHub-Api-Version': '2022-11-28',
  };
  if (options.contentType) {
    headers['Content-Type'] = options.contentType;
  }
  return fetch(url, {
    method: options.method ?? 'GET',
    headers,
    body: options.body,
  });
}

async function findExistingFlipClockGist(token: string): Promise<string | null> {
  const res = await githubRequest(token, 'https://api.github.com/gists?per_page=100');
  if (!res.ok) {
    if (res.status === 401) throw new Error('Token do GitHub inválido ou expirado.');
    if (res.status === 403) throw new Error('Token sem permissão de "gist".');
    throw new Error(`Erro ao listar Gists (HTTP ${res.status}).`);
  }
  const list = (await res.json()) as Array<{
    id: string;
    files?: Record<string, unknown>;
  }>;
  const match = list.find((g) => g.files && Object.prototype.hasOwnProperty.call(g.files, GIST_FILENAME));
  return match ? match.id : null;
}

function createWindow(): void {
  const iconPath = getIconPath();

  mainWindow = new BrowserWindow({
    title: 'FlipClock',
    width: DEFAULT_WIDTH,
    height: DEFAULT_HEIGHT,
    minWidth: 300,
    minHeight: 220,
    frame: false,
    autoHideMenuBar: true,
    transparent: false,
    backgroundColor: '#0d1018',
    resizable: true,
    maximizable: true,
    minimizable: true,
    icon: fs.existsSync(iconPath) ? iconPath : undefined,
    webPreferences: {
      preload: path.join(__dirname, 'preload.cjs'),
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: false,
      spellcheck: false,
      v8CacheOptions: 'none',
      backgroundThrottling: true,
    },
  });

  mainWindow.setMenuBarVisibility(false);

  if (process.env.VITE_DEV_SERVER_URL) {
    mainWindow.loadURL(process.env.VITE_DEV_SERVER_URL);
  } else if (isDev && process.env.ELECTRON_USE_DEV_SERVER === '1') {
    mainWindow.loadURL('http://localhost:5173');
  } else {
    mainWindow.loadFile(path.join(__dirname, '..', 'dist', 'index.html'));
  }

  mainWindow.on('closed', () => {
    mainWindow = null;
  });
}

app.whenReady().then(() => {
  app.setName('FlipClock');
  Menu.setApplicationMenu(null);
  createWindow();

  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) {
      createWindow();
    }
  });
});

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') {
    app.quit();
  }
});

ipcMain.handle('window:minimize', () => {
  mainWindow?.minimize();
});

ipcMain.handle('window:close', () => {
  mainWindow?.close();
});

ipcMain.handle('app:relaunch', () => {
  app.relaunch();
  app.exit(0);
});

ipcMain.handle('perf:get', () => ({
  mode: currentPerformanceMode,
  bootMode: bootPerformanceMode,
  hardwareAccelerationDisabled,
}));

ipcMain.handle('perf:set', (_event, mode: PerformanceMode) => {
  if (mode === 'full' || mode === 'balanced' || mode === 'ultra') {
    currentPerformanceMode = mode;
    try {
      writeJsonAtomic(getDevicePrefsPath(), { performanceMode: mode });
    } catch {
      // ignore disk errors
    }
  }
  return {
    mode: currentPerformanceMode,
    bootMode: bootPerformanceMode,
    hardwareAccelerationDisabled,
  };
});

ipcMain.handle('window:toggleAlwaysOnTop', () => {
  isAlwaysOnTop = !isAlwaysOnTop;
  mainWindow?.setAlwaysOnTop(isAlwaysOnTop, 'floating');
  return isAlwaysOnTop;
});

ipcMain.handle('window:getAlwaysOnTop', () => isAlwaysOnTop);

ipcMain.handle('window:setPanelOpen', () => {
  // Intentionally do not call setBounds() so OS Window Tiling keeps full control.
});

ipcMain.handle('storage:load', () => {
  try {
    const filePath = getStateFilePath();
    if (!fs.existsSync(filePath)) return null;
    const raw = fs.readFileSync(filePath, 'utf-8');
    return JSON.parse(raw);
  } catch {
    return null;
  }
});

ipcMain.handle('storage:save', (_event, data: unknown) => {
  try {
    writeJsonAtomic(getStateFilePath(), data);
    return true;
  } catch {
    return false;
  }
});

ipcMain.handle('notify:show', (_event, payload: { title: string; body: string }) => {
  if (Notification.isSupported()) {
    const iconPath = getIconPath();
    const notification = new Notification({
      title: payload.title,
      body: payload.body,
      icon: fs.existsSync(iconPath) ? iconPath : undefined,
      silent: true,
    });
    notification.show();
  }
});

/* =========================================================
   GITHUB GIST PRIVATE SYNC IPC
   ========================================================= */
ipcMain.handle('sync:getConfig', () => {
  const cfg = readSyncConfig();
  return {
    connected: Boolean(cfg.token),
    maskedToken: maskToken(cfg.token),
    gistId: cfg.gistId,
    autoSync: cfg.autoSync,
    lastSyncedAt: cfg.lastSyncedAt,
  };
});

ipcMain.handle(
  'sync:saveConfig',
  (_event, patch: { token?: string; gistId?: string | null; autoSync?: boolean }) => {
    const current = readSyncConfig();
    const next: SyncConfigFile = {
      token: patch.token !== undefined ? patch.token.trim() : current.token,
      gistId:
        patch.gistId !== undefined
          ? patch.gistId?.trim() || null
          : current.gistId,
      autoSync: patch.autoSync !== undefined ? patch.autoSync : current.autoSync,
      lastSyncedAt: current.lastSyncedAt,
    };
    writeJsonAtomic(getSyncConfigPath(), next);
    return {
      connected: Boolean(next.token),
      maskedToken: maskToken(next.token),
      gistId: next.gistId,
      autoSync: next.autoSync,
      lastSyncedAt: next.lastSyncedAt,
    };
  }
);

ipcMain.handle('sync:clearConfig', () => {
  try {
    const filePath = getSyncConfigPath();
    if (fs.existsSync(filePath)) fs.unlinkSync(filePath);
  } catch {
    // ignore
  }
  return {
    connected: false,
    maskedToken: '',
    gistId: null,
    autoSync: true,
    lastSyncedAt: null,
  };
});

ipcMain.handle('sync:run', async (_event, localState: SyncableState) => {
  const cfg = readSyncConfig();
  if (!cfg.token) {
    return { ok: false, error: 'Configure seu token do GitHub primeiro.' };
  }

  try {
    let gistId = cfg.gistId;
    let remoteState: SyncableState | null = null;

    if (!gistId) {
      gistId = await findExistingFlipClockGist(cfg.token);
    }

    if (gistId) {
      const getRes = await githubRequest(
        cfg.token,
        `https://api.github.com/gists/${encodeURIComponent(gistId)}`
      );
      if (getRes.status === 404) {
        gistId = null;
      } else if (!getRes.ok) {
        if (getRes.status === 401) throw new Error('Token do GitHub inválido ou expirado.');
        if (getRes.status === 403) throw new Error('Token sem permissão de "gist".');
        throw new Error(`Falha ao ler Gist (HTTP ${getRes.status}).`);
      } else {
        const gistData = (await getRes.json()) as {
          files?: Record<string, { content?: string; truncated?: boolean; raw_url?: string }>;
        };
        const fileEntry = gistData.files?.[GIST_FILENAME];
        if (fileEntry) {
          let rawContent = fileEntry.content ?? '';
          if (fileEntry.truncated && fileEntry.raw_url) {
            const rawRes = await githubRequest(cfg.token, fileEntry.raw_url);
            if (rawRes.ok) rawContent = await rawRes.text();
          }
          if (rawContent.trim()) {
            try {
              remoteState = JSON.parse(rawContent) as SyncableState;
            } catch {
              remoteState = null;
            }
          }
        }
      }
    }

    const merged = mergeStates(localState, remoteState);
    const serialized = JSON.stringify(merged, null, 2);

    if (gistId) {
      const patchRes = await githubRequest(
        cfg.token,
        `https://api.github.com/gists/${encodeURIComponent(gistId)}`,
        {
          method: 'PATCH',
          contentType: 'application/json',
          body: JSON.stringify({
            description: 'FlipClock Sync Data (Privado)',
            files: {
              [GIST_FILENAME]: { content: serialized },
            },
          }),
        }
      );
      if (!patchRes.ok) {
        throw new Error(`Falha ao salvar no Gist (HTTP ${patchRes.status}).`);
      }
    } else {
      const createRes = await githubRequest(cfg.token, 'https://api.github.com/gists', {
        method: 'POST',
        contentType: 'application/json',
        body: JSON.stringify({
          description: 'FlipClock Sync Data (Privado)',
          public: false,
          files: {
            [GIST_FILENAME]: { content: serialized },
          },
        }),
      });
      if (!createRes.ok) {
        if (createRes.status === 401) throw new Error('Token do GitHub inválido.');
        if (createRes.status === 403) throw new Error('Token sem permissão de "gist".');
        throw new Error(`Falha ao criar Gist privado (HTTP ${createRes.status}).`);
      }
      const created = (await createRes.json()) as { id: string };
      gistId = created.id;
    }

    const syncedAt = Date.now();
    writeJsonAtomic(getStateFilePath(), merged);
    writeJsonAtomic(getSyncConfigPath(), {
      ...cfg,
      gistId,
      lastSyncedAt: syncedAt,
    });

    return {
      ok: true,
      mergedState: merged,
      gistId,
      lastSyncedAt: syncedAt,
    };
  } catch (err) {
    const message =
      err instanceof Error
        ? err.message.includes('fetch failed')
          ? 'Sem conexão com a internet.'
          : err.message
        : 'Erro inesperado na sincronização.';
    return { ok: false, error: message };
  }
});

/* =========================================================
   NATIVE REPORT EXPORT & JSON BACKUP IMPORT
   ========================================================= */
ipcMain.handle(
  'file:saveText',
  async (
    _event,
    payload: {
      defaultName: string;
      content: string;
      filters: Array<{ name: string; extensions: string[] }>;
    }
  ) => {
    if (!mainWindow) return { saved: false };
    const result = await dialog.showSaveDialog(mainWindow, {
      defaultPath: path.join(app.getPath('documents'), payload.defaultName),
      filters: payload.filters,
    });
    if (result.canceled || !result.filePath) {
      return { saved: false };
    }
    fs.writeFileSync(result.filePath, payload.content, 'utf-8');
    return { saved: true, filePath: result.filePath };
  }
);

ipcMain.handle('file:importJson', async () => {
  if (!mainWindow) return { ok: false };
  const result = await dialog.showOpenDialog(mainWindow, {
    properties: ['openFile'],
    filters: [{ name: 'Backup JSON', extensions: ['json'] }],
  });
  if (result.canceled || result.filePaths.length === 0) {
    return { ok: false };
  }
  try {
    const raw = fs.readFileSync(result.filePaths[0], 'utf-8');
    const parsed = JSON.parse(raw);
    return { ok: true, data: parsed };
  } catch {
    return { ok: false, error: 'Arquivo JSON inválido.' };
  }
});
