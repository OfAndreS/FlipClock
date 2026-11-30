import { App as CapApp } from '@capacitor/app';
import { Capacitor } from '@capacitor/core';
import { Directory, Encoding, Filesystem } from '@capacitor/filesystem';
import { LocalNotifications } from '@capacitor/local-notifications';
import { Preferences } from '@capacitor/preferences';
import { Share } from '@capacitor/share';
import { StatusBar, Style } from '@capacitor/status-bar';
import { KeepAwake } from '@capacitor-community/keep-awake';
import type { SyncRunResult, SyncStatusInfo } from '../types/electron';
import {
  clearMobileSyncConfig,
  getMobileSyncConfig,
  runMobileGistSync,
  saveMobileSyncConfig,
} from './gistSync';

const STATE_STORAGE_KEY = 'flipclock_liquid_state_v2';
const TIMER_CHANNEL_ID = 'flipclock-timer';
const SCHEDULED_PHASE_NOTIFICATION_ID = 1001;
const IMMEDIATE_NOTIFICATION_ID = 1002;

export const isDesktop = (): boolean =>
  typeof window !== 'undefined' && Boolean(window.flipClockAPI);

export const isNativeMobile = (): boolean => Capacitor.isNativePlatform();

export const isAndroid = (): boolean => Capacitor.getPlatform() === 'android';

let notificationsReadyPromise: Promise<boolean> | null = null;
let webWakeLock: { release: () => Promise<void> } | null = null;

async function ensureNativeNotificationsReady(): Promise<boolean> {
  if (!isNativeMobile()) return false;
  if (notificationsReadyPromise) return notificationsReadyPromise;

  notificationsReadyPromise = (async () => {
    try {
      const perm = await LocalNotifications.checkPermissions();
      if (perm.display !== 'granted') {
        const req = await LocalNotifications.requestPermissions();
        if (req.display !== 'granted') {
          return false;
        }
      }

      if (isAndroid()) {
        await LocalNotifications.createChannel({
          id: TIMER_CHANNEL_ID,
          name: 'Alertas do FlipClock',
          description: 'Avisos quando um ciclo Pomodoro ou Timer termina.',
          importance: 4,
          visibility: 1,
          vibration: true,
        });
      }
      return true;
    } catch {
      return false;
    }
  })();

  return notificationsReadyPromise;
}

export async function initMobileChrome(): Promise<void> {
  if (!isNativeMobile()) return;
  try {
    await StatusBar.setStyle({ style: Style.Dark });
    if (isAndroid()) {
      await StatusBar.setBackgroundColor({ color: '#0d1018' });
      await StatusBar.setOverlaysWebView({ overlay: false });
    }
  } catch {
    // ignore on platforms without StatusBar support
  }
}

export async function loadPersistedState(): Promise<unknown | null> {
  if (window.flipClockAPI) {
    return window.flipClockAPI.loadState();
  }

  if (isNativeMobile()) {
    try {
      const { value } = await Preferences.get({ key: STATE_STORAGE_KEY });
      if (value) return JSON.parse(value);
    } catch {
      // fall through to localStorage
    }
  }

  try {
    const raw = window.localStorage.getItem(STATE_STORAGE_KEY);
    return raw ? JSON.parse(raw) : null;
  } catch {
    return null;
  }
}

export async function savePersistedState(data: unknown): Promise<boolean> {
  if (window.flipClockAPI) {
    return window.flipClockAPI.saveState(data);
  }

  const serialized = JSON.stringify(data);
  let ok = false;

  try {
    window.localStorage.setItem(STATE_STORAGE_KEY, serialized);
    ok = true;
  } catch {
    // ignore quota errors
  }

  if (isNativeMobile()) {
    try {
      await Preferences.set({ key: STATE_STORAGE_KEY, value: serialized });
      ok = true;
    } catch {
      // ignore preference errors
    }
  }

  return ok;
}

export async function getSyncConfig(): Promise<SyncStatusInfo> {
  if (window.flipClockAPI) {
    return window.flipClockAPI.getSyncConfig();
  }
  return getMobileSyncConfig();
}

export async function saveSyncConfig(patch: {
  token?: string;
  gistId?: string | null;
  autoSync?: boolean;
}): Promise<SyncStatusInfo> {
  if (window.flipClockAPI) {
    return window.flipClockAPI.saveSyncConfig(patch);
  }
  return saveMobileSyncConfig(patch);
}

export async function clearSyncConfig(): Promise<SyncStatusInfo> {
  if (window.flipClockAPI) {
    return window.flipClockAPI.clearSyncConfig();
  }
  return clearMobileSyncConfig();
}

export async function runSync(localState: unknown): Promise<SyncRunResult> {
  if (window.flipClockAPI) {
    return window.flipClockAPI.runSync(localState);
  }
  return runMobileGistSync(localState);
}

export async function notifyNow(title: string, body: string): Promise<void> {
  if (window.flipClockAPI) {
    await window.flipClockAPI.notify(title, body);
    return;
  }

  if (isNativeMobile()) {
    const ready = await ensureNativeNotificationsReady();
    if (!ready) return;
    try {
      await LocalNotifications.schedule({
        notifications: [
          {
            id: IMMEDIATE_NOTIFICATION_ID,
            title,
            body,
            channelId: TIMER_CHANNEL_ID,
            schedule: { at: new Date(Date.now() + 250) },
          },
        ],
      });
    } catch {
      // ignore notification errors
    }
  }
}

export async function schedulePhaseNotification(
  title: string,
  body: string,
  fireAtMs: number
): Promise<void> {
  if (!isNativeMobile()) return;
  if (fireAtMs <= Date.now() + 1000) return;

  const ready = await ensureNativeNotificationsReady();
  if (!ready) return;

  try {
    await LocalNotifications.cancel({
      notifications: [{ id: SCHEDULED_PHASE_NOTIFICATION_ID }],
    });
    await LocalNotifications.schedule({
      notifications: [
        {
          id: SCHEDULED_PHASE_NOTIFICATION_ID,
          title,
          body,
          channelId: TIMER_CHANNEL_ID,
          schedule: {
            at: new Date(fireAtMs),
            allowWhileIdle: true,
          },
        },
      ],
    });
  } catch {
    // ignore scheduling errors
  }
}

export async function cancelScheduledPhaseNotification(): Promise<void> {
  if (!isNativeMobile()) return;
  try {
    await LocalNotifications.cancel({
      notifications: [{ id: SCHEDULED_PHASE_NOTIFICATION_ID }],
    });
  } catch {
    // ignore
  }
}

export async function setKeepAwake(enabled: boolean): Promise<void> {
  if (isNativeMobile()) {
    try {
      if (enabled) {
        await KeepAwake.keepAwake();
      } else {
        await KeepAwake.allowSleep();
      }
    } catch {
      // ignore
    }
    return;
  }

  // Optional Web Screen Wake Lock fallback (mobile browsers / PWA)
  const nav = navigator as Navigator & {
    wakeLock?: { request: (type: 'screen') => Promise<{ release: () => Promise<void> }> };
  };
  if (!nav.wakeLock) return;

  try {
    if (enabled && !webWakeLock) {
      webWakeLock = await nav.wakeLock.request('screen');
    } else if (!enabled && webWakeLock) {
      await webWakeLock.release();
      webWakeLock = null;
    }
  } catch {
    // ignore browser wake lock rejections
  }
}

export async function saveTextFilePlatform(payload: {
  defaultName: string;
  content: string;
  filters: Array<{ name: string; extensions: string[] }>;
}): Promise<boolean> {
  if (window.flipClockAPI) {
    const res = await window.flipClockAPI.saveTextFile(payload);
    return Boolean(res.saved);
  }

  if (isNativeMobile()) {
    try {
      const written = await Filesystem.writeFile({
        path: payload.defaultName,
        data: payload.content,
        directory: Directory.Cache,
        encoding: Encoding.UTF8,
      });
      await Share.share({
        title: payload.defaultName,
        url: written.uri,
        dialogTitle: 'Salvar ou compartilhar relatório',
      });
      return true;
    } catch {
      return false;
    }
  }

  const blob = new Blob([payload.content], { type: 'text/plain;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = payload.defaultName;
  a.click();
  URL.revokeObjectURL(url);
  return true;
}

export async function importJsonFilePlatform(): Promise<{
  ok: boolean;
  data?: unknown;
  error?: string;
}> {
  if (window.flipClockAPI) {
    return window.flipClockAPI.importJsonFile();
  }

  return new Promise((resolve) => {
    const input = document.createElement('input');
    input.type = 'file';
    input.accept = '.json,application/json';
    input.style.display = 'none';

    const cleanup = () => {
      input.remove();
    };

    input.onchange = async () => {
      const file = input.files?.[0];
      cleanup();
      if (!file) {
        resolve({ ok: false });
        return;
      }
      try {
        const raw = await file.text();
        const parsed = JSON.parse(raw);
        resolve({ ok: true, data: parsed });
      } catch {
        resolve({ ok: false, error: 'Arquivo JSON inválido.' });
      }
    };

    input.oncancel = () => {
      cleanup();
      resolve({ ok: false });
    };

    document.body.appendChild(input);
    input.click();
  });
}

export function subscribeBackButton(handler: () => boolean): () => void {
  if (!isAndroid()) return () => {};

  let disposed = false;
  let removeFn: (() => Promise<void>) | null = null;

  CapApp.addListener('backButton', () => {
    const handled = handler();
    if (!handled) {
      CapApp.minimizeApp().catch(() => {});
    }
  })
    .then((handle) => {
      if (disposed) {
        handle.remove().catch(() => {});
      } else {
        removeFn = () => handle.remove();
      }
    })
    .catch(() => {});

  return () => {
    disposed = true;
    if (removeFn) removeFn().catch(() => {});
  };
}

export function subscribeAppResume(handler: () => void): () => void {
  const onVisibility = () => {
    if (!document.hidden) handler();
  };
  document.addEventListener('visibilitychange', onVisibility);

  let disposed = false;
  let removeFn: (() => Promise<void>) | null = null;

  if (isNativeMobile()) {
    CapApp.addListener('appStateChange', ({ isActive }) => {
      if (isActive) handler();
    })
      .then((handle) => {
        if (disposed) {
          handle.remove().catch(() => {});
        } else {
          removeFn = () => handle.remove();
        }
      })
      .catch(() => {});
  }

  return () => {
    disposed = true;
    document.removeEventListener('visibilitychange', onVisibility);
    if (removeFn) removeFn().catch(() => {});
  };
}
