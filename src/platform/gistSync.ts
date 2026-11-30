import { Capacitor } from '@capacitor/core';
import { Preferences } from '@capacitor/preferences';
import type { SyncRunResult, SyncStatusInfo } from '../types/electron';

const GIST_FILENAME = 'flipclock-sync.json';
const SYNC_CONFIG_KEY = 'flipclock_sync_config_v1';

interface SyncConfigStored {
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

const DEFAULT_CONFIG: SyncConfigStored = {
  token: '',
  gistId: null,
  autoSync: true,
  lastSyncedAt: null,
};

function maskToken(token: string): string {
  if (!token) return '';
  if (token.length <= 8) return '••••••••';
  return `${token.slice(0, 4)}••••${token.slice(-4)}`;
}

function toStatusInfo(cfg: SyncConfigStored): SyncStatusInfo {
  return {
    connected: Boolean(cfg.token),
    maskedToken: maskToken(cfg.token),
    gistId: cfg.gistId,
    autoSync: cfg.autoSync,
    lastSyncedAt: cfg.lastSyncedAt,
  };
}

async function readSyncConfigRaw(): Promise<SyncConfigStored> {
  try {
    let raw: string | null = null;
    if (Capacitor.isNativePlatform()) {
      const res = await Preferences.get({ key: SYNC_CONFIG_KEY });
      raw = res.value;
    } else {
      raw = window.localStorage.getItem(SYNC_CONFIG_KEY);
    }
    if (!raw) return { ...DEFAULT_CONFIG };
    const parsed = JSON.parse(raw) as Partial<SyncConfigStored>;
    return {
      token: typeof parsed.token === 'string' ? parsed.token : '',
      gistId: typeof parsed.gistId === 'string' && parsed.gistId ? parsed.gistId : null,
      autoSync: parsed.autoSync !== false,
      lastSyncedAt: typeof parsed.lastSyncedAt === 'number' ? parsed.lastSyncedAt : null,
    };
  } catch {
    return { ...DEFAULT_CONFIG };
  }
}

async function writeSyncConfigRaw(cfg: SyncConfigStored): Promise<void> {
  const serialized = JSON.stringify(cfg);
  if (Capacitor.isNativePlatform()) {
    await Preferences.set({ key: SYNC_CONFIG_KEY, value: serialized });
  } else {
    try {
      window.localStorage.setItem(SYNC_CONFIG_KEY, serialized);
    } catch {
      // ignore storage quota errors
    }
  }
}

export async function getMobileSyncConfig(): Promise<SyncStatusInfo> {
  const cfg = await readSyncConfigRaw();
  return toStatusInfo(cfg);
}

export async function saveMobileSyncConfig(patch: {
  token?: string;
  gistId?: string | null;
  autoSync?: boolean;
}): Promise<SyncStatusInfo> {
  const current = await readSyncConfigRaw();
  const next: SyncConfigStored = {
    token: patch.token !== undefined ? patch.token.trim() : current.token,
    gistId:
      patch.gistId !== undefined
        ? patch.gistId?.trim() || null
        : current.gistId,
    autoSync: patch.autoSync !== undefined ? patch.autoSync : current.autoSync,
    lastSyncedAt: current.lastSyncedAt,
  };
  await writeSyncConfigRaw(next);
  return toStatusInfo(next);
}

export async function clearMobileSyncConfig(): Promise<SyncStatusInfo> {
  if (Capacitor.isNativePlatform()) {
    await Preferences.remove({ key: SYNC_CONFIG_KEY });
  } else {
    try {
      window.localStorage.removeItem(SYNC_CONFIG_KEY);
    } catch {
      // ignore
    }
  }
  return toStatusInfo({ ...DEFAULT_CONFIG });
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

  const presetMap = new Map<string, { id: string; builtIn?: boolean } & Record<string, unknown>>();
  for (const p of Array.isArray(remote.presets) ? remote.presets : []) {
    if (p && p.id) presetMap.set(p.id, p);
  }
  for (const p of Array.isArray(local.presets) ? local.presets : []) {
    if (p && p.id) presetMap.set(p.id, p);
  }

  return {
    presets: Array.from(presetMap.values()),
    activePresetId: remoteNewer
      ? remote.activePresetId ?? local.activePresetId
      : local.activePresetId,
    customTimerMinutes: remoteNewer
      ? remote.customTimerMinutes ?? local.customTimerMinutes
      : local.customTimerMinutes,
    groups: mergedGroups.length > 0 ? mergedGroups : local.groups,
    activeGroupId: remoteNewer
      ? remote.activeGroupId ?? local.activeGroupId
      : local.activeGroupId,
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
  const match = list.find(
    (g) => g.files && Object.prototype.hasOwnProperty.call(g.files, GIST_FILENAME)
  );
  return match ? match.id : null;
}

export async function runMobileGistSync(localState: unknown): Promise<SyncRunResult> {
  const cfg = await readSyncConfigRaw();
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

    const merged = mergeStates((localState ?? {}) as SyncableState, remoteState);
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
    await writeSyncConfigRaw({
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
    const msg = err instanceof Error ? err.message : '';
    const isOffline =
      msg.includes('Failed to fetch') ||
      msg.includes('NetworkError') ||
      msg.includes('fetch failed');
    return {
      ok: false,
      error: isOffline
        ? 'Sem conexão com a internet.'
        : msg || 'Erro inesperado na sincronização.',
    };
  }
}
