import React, { useEffect, useMemo, useRef, useState } from 'react';
import {
  Check,
  ChevronLeft,
  ChevronRight,
  Cloud,
  Download,
  FileJson,
  FileSpreadsheet,
  FileText,
  Pencil,
  Plus,
  RefreshCw,
  SlidersHorizontal,
  Trash2,
  Upload,
  X,
} from 'lucide-react';
import { GROUP_COLOR_PALETTE } from '../data/defaults';
import { formatDurationShort, getDateKey } from '../hooks/useFlipClockEngine';
import { importJsonFilePlatform } from '../platform';
import { FocusGroup, FocusSession, PersistedState, StatsPeriod, SyncStatusInfo } from '../types/app';
import { buildCsvReport, buildMarkdownReport, saveTextReport } from '../utils/reportExport';
import { SyncSheet } from './SyncSheet';

interface StatsOverlayProps {
  groups: FocusGroup[];
  activeGroupId: string;
  sessions: FocusSession[];
  syncInfo: SyncStatusInfo;
  syncing: boolean;
  syncError: string | null;
  onClose: () => void;
  onSelectActiveGroup: (id: string) => void;
  onAddGroup: (name: string, color: string) => void;
  onUpdateGroup: (id: string, patch: Partial<Pick<FocusGroup, 'name' | 'color'>>) => void;
  onDeleteGroup: (id: string) => void;
  onDeleteSession: (id: string) => void;
  onUpdateSessionNote: (id: string, note: string) => void;
  onConnectSync: (token: string, gistId?: string) => Promise<boolean>;
  onSyncNow: () => Promise<boolean>;
  onToggleAutoSync: (enabled: boolean) => Promise<void>;
  onDisconnectSync: () => Promise<void>;
  onBuildBackupPayload: () => PersistedState;
  onImportBackup: (data: Partial<PersistedState>) => void;
}

interface BarBucket {
  key: string;
  label: string;
  tooltipTitle: string;
  totalSeconds: number;
  isHighlight?: boolean;
  segments: { groupId: string; color: string; name: string; seconds: number }[];
}

const WEEKDAYS = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
const WEEKDAYS_FULL = ['Domingo', 'Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado'];
const MONTHS_SHORT = [
  'Jan',
  'Fev',
  'Mar',
  'Abr',
  'Mai',
  'Jun',
  'Jul',
  'Ago',
  'Set',
  'Out',
  'Nov',
  'Dez',
];
const ARCHIVED_GROUP: FocusGroup = {
  id: '__archived',
  name: 'Outro',
  color: '#7c8aa3',
};

function formatDayMonth(d: Date): string {
  return `${String(d.getDate()).padStart(2, '0')}/${String(d.getMonth() + 1).padStart(2, '0')}`;
}

function formatSessionTime(timestamp: number, todayKey: string): string {
  const d = new Date(timestamp);
  const key = getDateKey(d);
  const hh = String(d.getHours()).padStart(2, '0');
  const mm = String(d.getMinutes()).padStart(2, '0');
  if (key === todayKey) return `Hoje · ${hh}:${mm}`;
  return `${formatDayMonth(d)} · ${hh}:${mm}`;
}

function addDays(base: Date, days: number): Date {
  const d = new Date(base);
  d.setDate(d.getDate() + days);
  return d;
}

export const StatsOverlay: React.FC<StatsOverlayProps> = ({
  groups,
  activeGroupId,
  sessions,
  syncInfo,
  syncing,
  syncError,
  onClose,
  onSelectActiveGroup,
  onAddGroup,
  onUpdateGroup,
  onDeleteGroup,
  onDeleteSession,
  onUpdateSessionNote,
  onConnectSync,
  onSyncNow,
  onToggleAutoSync,
  onDisconnectSync,
  onBuildBackupPayload,
  onImportBackup,
}) => {
  const [period, setPeriod] = useState<StatsPeriod>('7d');
  const [periodOffset, setPeriodOffset] = useState<number>(0);
  const [filterGroupId, setFilterGroupId] = useState<string>('all');
  const [creatingGroup, setCreatingGroup] = useState(false);
  const [managingGroups, setManagingGroups] = useState(false);
  const [syncOpen, setSyncOpen] = useState(false);
  const [exportMenuOpen, setExportMenuOpen] = useState(false);
  const [toastMsg, setToastMsg] = useState<string | null>(null);

  const [newGroupName, setNewGroupName] = useState('');
  const [newGroupColor, setNewGroupColor] = useState(GROUP_COLOR_PALETTE[0]);
  const [editingGroupId, setEditingGroupId] = useState<string | null>(null);
  const [editingName, setEditingName] = useState('');
  const [editingSessionId, setEditingSessionId] = useState<string | null>(null);
  const [editingSessionNote, setEditingSessionNote] = useState('');

  const exportMenuRef = useRef<HTMLDivElement | null>(null);

  const showToast = (msg: string) => {
    setToastMsg(msg);
    window.setTimeout(() => setToastMsg((curr) => (curr === msg ? null : curr)), 2600);
  };

  useEffect(() => {
    if (!exportMenuOpen) return;
    const onPointerDown = (e: PointerEvent) => {
      if (exportMenuRef.current && !exportMenuRef.current.contains(e.target as Node)) {
        setExportMenuOpen(false);
      }
    };
    window.addEventListener('pointerdown', onPointerDown);
    return () => window.removeEventListener('pointerdown', onPointerDown);
  }, [exportMenuOpen]);

  const groupMap = useMemo(() => {
    const map = new Map<string, FocusGroup>();
    for (const g of groups) map.set(g.id, g);
    return map;
  }, [groups]);

  const resolveGroup = (groupId: string): FocusGroup =>
    groupMap.get(groupId) ?? ARCHIVED_GROUP;

  const today = useMemo(() => new Date(), []);
  const todayKey = useMemo(() => getDateKey(today), [today]);

  // Compute current period window & previous period window for comparisons
  const dateRange = useMemo(() => {
    if (period === 'today') {
      const target = addDays(today, periodOffset);
      const prev = addDays(target, -1);
      const key = getDateKey(target);
      const label =
        periodOffset === 0
          ? 'Hoje'
          : periodOffset === -1
            ? 'Ontem'
            : `${formatDayMonth(target)}/${target.getFullYear()}`;
      return {
        startDate: target,
        endDate: target,
        startKey: key,
        endKey: key,
        prevStartKey: getDateKey(prev),
        prevEndKey: getDateKey(prev),
        label,
      };
    }

    if (period === '7d') {
      const end = addDays(today, periodOffset * 7);
      const start = addDays(end, -6);
      const prevEnd = addDays(start, -1);
      const prevStart = addDays(prevEnd, -6);
      return {
        startDate: start,
        endDate: end,
        startKey: getDateKey(start),
        endKey: getDateKey(end),
        prevStartKey: getDateKey(prevStart),
        prevEndKey: getDateKey(prevEnd),
        label: `${formatDayMonth(start)} – ${formatDayMonth(end)}`,
      };
    }

    if (period === '30d') {
      const end = addDays(today, periodOffset * 30);
      const start = addDays(end, -29);
      const prevEnd = addDays(start, -1);
      const prevStart = addDays(prevEnd, -29);
      return {
        startDate: start,
        endDate: end,
        startKey: getDateKey(start),
        endKey: getDateKey(end),
        prevStartKey: getDateKey(prevStart),
        prevEndKey: getDateKey(prevEnd),
        label: `${formatDayMonth(start)} – ${formatDayMonth(end)}`,
      };
    }

    // 1y: 12 calendar months ending at (today month + periodOffset * 12)
    const endMonthDate = new Date(
      today.getFullYear() + periodOffset,
      today.getMonth() + 1,
      0
    );
    const clampedEnd = periodOffset === 0 ? today : endMonthDate;
    const startMonthDate = new Date(
      clampedEnd.getFullYear(),
      clampedEnd.getMonth() - 11,
      1
    );
    const prevEndDate = new Date(
      startMonthDate.getFullYear(),
      startMonthDate.getMonth(),
      0
    );
    const prevStartDate = new Date(
      prevEndDate.getFullYear(),
      prevEndDate.getMonth() - 11,
      1
    );

    const startLbl = `${MONTHS_SHORT[startMonthDate.getMonth()]}/${String(startMonthDate.getFullYear()).slice(-2)}`;
    const endLbl = `${MONTHS_SHORT[clampedEnd.getMonth()]}/${String(clampedEnd.getFullYear()).slice(-2)}`;

    return {
      startDate: startMonthDate,
      endDate: clampedEnd,
      startKey: getDateKey(startMonthDate),
      endKey: getDateKey(clampedEnd),
      prevStartKey: getDateKey(prevStartDate),
      prevEndKey: getDateKey(prevEndDate),
      label: `${startLbl} – ${endLbl}`,
    };
  }, [period, periodOffset, today]);

  const periodSessions = useMemo(
    () =>
      sessions.filter(
        (s) => s.dateKey >= dateRange.startKey && s.dateKey <= dateRange.endKey
      ),
    [sessions, dateRange]
  );

  const prevPeriodSessions = useMemo(
    () =>
      sessions.filter(
        (s) => s.dateKey >= dateRange.prevStartKey && s.dateKey <= dateRange.prevEndKey
      ),
    [sessions, dateRange]
  );

  const filteredSessions = useMemo(
    () =>
      filterGroupId === 'all'
        ? periodSessions
        : periodSessions.filter((s) => s.groupId === filterGroupId),
    [periodSessions, filterGroupId]
  );

  const filteredPrevSessions = useMemo(
    () =>
      filterGroupId === 'all'
        ? prevPeriodSessions
        : prevPeriodSessions.filter((s) => s.groupId === filterGroupId),
    [prevPeriodSessions, filterGroupId]
  );

  // Core KPIs + delta comparison + historical personal records
  const metrics = useMemo(() => {
    const totalSeconds = filteredSessions.reduce((acc, s) => acc + s.durationSeconds, 0);
    const prevTotalSeconds = filteredPrevSessions.reduce(
      (acc, s) => acc + s.durationSeconds,
      0
    );

    let deltaPct: number | null = null;
    if (prevTotalSeconds > 0) {
      deltaPct = Math.round(((totalSeconds - prevTotalSeconds) / prevTotalSeconds) * 100);
    } else if (totalSeconds > 0) {
      deltaPct = 100;
    }

    const activeDayKeys = new Set(filteredSessions.map((s) => s.dateKey));
    const avgDailySeconds = Math.round(totalSeconds / Math.max(1, activeDayKeys.size));

    // All-time totals (filtered by selected group if active)
    const allFiltered =
      filterGroupId === 'all'
        ? sessions
        : sessions.filter((s) => s.groupId === filterGroupId);

    const dayTotals = new Map<string, number>();
    const monthTotals = new Map<string, number>();
    for (const s of allFiltered) {
      dayTotals.set(s.dateKey, (dayTotals.get(s.dateKey) ?? 0) + s.durationSeconds);
      const monthKey = s.dateKey.slice(0, 7);
      monthTotals.set(monthKey, (monthTotals.get(monthKey) ?? 0) + s.durationSeconds);
    }

    // Current streak
    let streakDays = 0;
    const todayTotal = dayTotals.get(todayKey) ?? 0;
    const startOffset = todayTotal >= 60 ? 0 : 1;
    for (let offset = startOffset; offset < 400; offset++) {
      const d = addDays(today, -offset);
      if ((dayTotals.get(getDateKey(d)) ?? 0) >= 60) {
        streakDays++;
      } else {
        break;
      }
    }

    // All-time longest streak record
    const qualifyingDays = Array.from(dayTotals.entries())
      .filter(([, sec]) => sec >= 60)
      .map(([k]) => k)
      .sort();
    let longestStreak = 0;
    let runningStreak = 0;
    let prevDateMs: number | null = null;
    for (const key of qualifyingDays) {
      const ms = new Date(`${key}T12:00:00`).getTime();
      if (prevDateMs !== null && Math.round((ms - prevDateMs) / 86400000) === 1) {
        runningStreak++;
      } else {
        runningStreak = 1;
      }
      if (runningStreak > longestStreak) longestStreak = runningStreak;
      prevDateMs = ms;
    }

    // Best day record
    let bestDayKey = '';
    let bestDaySec = 0;
    for (const [k, sec] of dayTotals.entries()) {
      if (sec > bestDaySec) {
        bestDaySec = sec;
        bestDayKey = k;
      }
    }
    const bestDayLabel =
      bestDaySec > 0 && bestDayKey
        ? `${formatDurationShort(bestDaySec)} · ${bestDayKey.slice(8, 10)}/${bestDayKey.slice(5, 7)}`
        : '—';

    // Best month record
    let bestMonthKey = '';
    let bestMonthSec = 0;
    for (const [k, sec] of monthTotals.entries()) {
      if (sec > bestMonthSec) {
        bestMonthSec = sec;
        bestMonthKey = k;
      }
    }
    let bestMonthLabel = '—';
    if (bestMonthSec > 0 && bestMonthKey) {
      const [yr, mo] = bestMonthKey.split('-');
      const moIdx = Math.max(0, Math.min(11, Number(mo) - 1));
      bestMonthLabel = `${formatDurationShort(bestMonthSec)} · ${MONTHS_SHORT[moIdx]}/${yr.slice(-2)}`;
    }

    // Peak time of day
    const shifts = { Manhã: 0, Tarde: 0, Noite: 0 };
    for (const s of filteredSessions) {
      const hr = new Date(s.startedAt).getHours();
      if (hr >= 5 && hr < 12) shifts.Manhã += s.durationSeconds;
      else if (hr >= 12 && hr < 18) shifts.Tarde += s.durationSeconds;
      else shifts.Noite += s.durationSeconds;
    }
    let bestShift = '—';
    let bestShiftSec = 0;
    for (const [label, sec] of Object.entries(shifts)) {
      if (sec > bestShiftSec) {
        bestShiftSec = sec;
        bestShift = label;
      }
    }

    // Most productive weekday (Seg -> Dom) across filtered history (or active period if non-empty)
    const weekdayTotals = [0, 0, 0, 0, 0, 0, 0];
    const weekdaySource = filteredSessions.length > 0 ? filteredSessions : allFiltered;
    for (const s of weekdaySource) {
      const dow = new Date(`${s.dateKey}T12:00:00`).getDay();
      if (dow >= 0 && dow <= 6) {
        weekdayTotals[dow] += s.durationSeconds;
      }
    }
    let bestDow = -1;
    let bestDowSec = 0;
    for (let i = 0; i < 7; i++) {
      if (weekdayTotals[i] > bestDowSec) {
        bestDowSec = weekdayTotals[i];
        bestDow = i;
      }
    }
    const bestWeekdayLabel = bestDow >= 0 ? WEEKDAYS_FULL[bestDow] : '—';

    return {
      totalSeconds,
      deltaPct,
      avgDailySeconds,
      streakDays,
      longestStreak,
      bestDayLabel,
      bestMonthLabel,
      bestWeekdayLabel,
      bestShift,
    };
  }, [filteredSessions, filteredPrevSessions, sessions, filterGroupId, today, todayKey]);

  // Stacked activity bars (3h blocks / 7 days / 30 days / 12 months)
  const activityBars = useMemo<BarBucket[]>(() => {
    const buildSegments = (list: FocusSession[]) => {
      const byGroup = new Map<string, number>();
      for (const s of list) {
        byGroup.set(s.groupId, (byGroup.get(s.groupId) ?? 0) + s.durationSeconds);
      }
      return Array.from(byGroup.entries())
        .map(([gId, sec]) => {
          const g = resolveGroup(gId);
          return { groupId: gId, color: g.color, name: g.name, seconds: sec };
        })
        .sort((a, b) => b.seconds - a.seconds);
    };

    if (period === 'today') {
      const slots: BarBucket[] = [];
      for (let h = 0; h < 24; h += 3) {
        const list = filteredSessions.filter((s) => {
          const hr = new Date(s.startedAt).getHours();
          return hr >= h && hr < h + 3;
        });
        const total = list.reduce((acc, s) => acc + s.durationSeconds, 0);
        const nowHour = today.getHours();
        slots.push({
          key: `h-${h}`,
          label: `${String(h).padStart(2, '0')}h`,
          tooltipTitle: `${String(h).padStart(2, '0')}h–${String(h + 3).padStart(2, '0')}h`,
          totalSeconds: total,
          isHighlight: periodOffset === 0 && nowHour >= h && nowHour < h + 3,
          segments: buildSegments(list),
        });
      }
      return slots;
    }

    if (period === '1y') {
      const months: BarBucket[] = [];
      const currentMonthKey = todayKey.slice(0, 7);
      for (let i = 0; i < 12; i++) {
        const d = new Date(
          dateRange.startDate.getFullYear(),
          dateRange.startDate.getMonth() + i,
          1
        );
        const monthKey = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;
        const list = filteredSessions.filter((s) => s.dateKey.startsWith(monthKey));
        const total = list.reduce((acc, s) => acc + s.durationSeconds, 0);
        months.push({
          key: monthKey,
          label: MONTHS_SHORT[d.getMonth()],
          tooltipTitle: `${MONTHS_SHORT[d.getMonth()]} ${d.getFullYear()}`,
          totalSeconds: total,
          isHighlight: monthKey === currentMonthKey,
          segments: buildSegments(list),
        });
      }
      return months;
    }

    const daysCount = period === '7d' ? 7 : 30;
    const result: BarBucket[] = [];
    for (let i = 0; i < daysCount; i++) {
      const d = addDays(dateRange.startDate, i);
      const key = getDateKey(d);
      const list = filteredSessions.filter((s) => s.dateKey === key);
      const total = list.reduce((acc, s) => acc + s.durationSeconds, 0);
      const dd = String(d.getDate()).padStart(2, '0');
      result.push({
        key,
        label:
          period === '7d'
            ? WEEKDAYS[d.getDay()]
            : i % 5 === 0 || i === daysCount - 1
              ? dd
              : '',
        tooltipTitle: `${WEEKDAYS[d.getDay()]} ${formatDayMonth(d)}`,
        totalSeconds: total,
        isHighlight: key === todayKey,
        segments: buildSegments(list),
      });
    }
    return result;
  }, [period, periodOffset, dateRange, filteredSessions, today, todayKey, groupMap]);

  const maxBarSeconds = useMemo(
    () => Math.max(60, ...activityBars.map((b) => b.totalSeconds)),
    [activityBars]
  );

  // Group distribution (Donut)
  const distribution = useMemo(() => {
    const byGroup = new Map<string, number>();
    for (const s of periodSessions) {
      byGroup.set(s.groupId, (byGroup.get(s.groupId) ?? 0) + s.durationSeconds);
    }
    const total = Array.from(byGroup.values()).reduce((a, b) => a + b, 0);
    const items = Array.from(byGroup.entries())
      .map(([gId, sec]) => {
        const g = resolveGroup(gId);
        return {
          groupId: gId,
          name: g.name,
          color: g.color,
          seconds: sec,
          pct: total > 0 ? Math.round((sec / total) * 100) : 0,
        };
      })
      .sort((a, b) => b.seconds - a.seconds);

    return { total, items };
  }, [periodSessions, groupMap]);

  // Heatmap (30 days for short views, full 52 weeks / 364 days for 1y view!)
  const heatmapData = useMemo(() => {
    const allFiltered =
      filterGroupId === 'all'
        ? sessions
        : sessions.filter((s) => s.groupId === filterGroupId);
    const dayTotals = new Map<string, number>();
    for (const s of allFiltered) {
      dayTotals.set(s.dateKey, (dayTotals.get(s.dateKey) ?? 0) + s.durationSeconds);
    }

    const totalDays = period === '1y' ? 364 : 30;
    const endRef = dateRange.endDate;
    const rawDays: Array<{ key: string; label: string; seconds: number; isToday: boolean }> = [];
    let maxDay = 0;

    for (let offset = totalDays - 1; offset >= 0; offset--) {
      const d = addDays(endRef, -offset);
      const key = getDateKey(d);
      const sec = dayTotals.get(key) ?? 0;
      if (sec > maxDay) maxDay = sec;
      rawDays.push({
        key,
        label: `${formatDayMonth(d)}/${String(d.getFullYear()).slice(-2)}`,
        seconds: sec,
        isToday: key === todayKey,
      });
    }

    return rawDays.map((item) => {
      let level = 0;
      if (item.seconds > 0 && maxDay > 0) {
        const ratio = item.seconds / maxDay;
        if (ratio >= 0.75) level = 4;
        else if (ratio >= 0.45) level = 3;
        else if (ratio >= 0.2) level = 2;
        else level = 1;
      }
      return { ...item, level };
    });
  }, [sessions, filterGroupId, period, dateRange.endDate, todayKey]);

  // Donut SVG geometry
  const donutRadius = 40;
  const donutCircumference = 2 * Math.PI * donutRadius;
  let donutOffsetAcc = 0;

  const handleSelectPeriod = (next: StatsPeriod) => {
    setPeriod(next);
    setPeriodOffset(0);
  };

  const handleCreateGroup = (e: React.FormEvent) => {
    e.preventDefault();
    if (!newGroupName.trim()) return;
    onAddGroup(newGroupName, newGroupColor);
    setNewGroupName('');
    setNewGroupColor(
      GROUP_COLOR_PALETTE[(groups.length + 1) % GROUP_COLOR_PALETTE.length]
    );
    setCreatingGroup(false);
  };

  const startEditGroup = (g: FocusGroup) => {
    setEditingGroupId(g.id);
    setEditingName(g.name);
  };

  const saveEditGroup = (gId: string) => {
    if (editingName.trim()) {
      onUpdateGroup(gId, { name: editingName });
    }
    setEditingGroupId(null);
  };

  // Report export & backup import handlers
  const handleExportCsv = async () => {
    setExportMenuOpen(false);
    const csv = buildCsvReport(filteredSessions, groups);
    const ok = await saveTextReport(`flipclock-${period}-${dateRange.endKey}.csv`, csv, [
      { name: 'Planilha CSV', extensions: ['csv'] },
    ]);
    if (ok) showToast('Relatório CSV salvo!');
  };

  const handleExportMarkdown = async () => {
    setExportMenuOpen(false);
    const filterLabel =
      filterGroupId === 'all' ? 'Todos os grupos' : resolveGroup(filterGroupId).name;
    const md = buildMarkdownReport({
      rangeLabel: dateRange.label,
      filterLabel,
      totalSeconds: metrics.totalSeconds,
      avgDailySeconds: metrics.avgDailySeconds,
      streakDays: metrics.streakDays,
      bestShift: metrics.bestShift,
      bestWeekdayLabel: metrics.bestWeekdayLabel,
      deltaPct: metrics.deltaPct,
      bestDayLabel: metrics.bestDayLabel,
      longestStreak: metrics.longestStreak,
      bestMonthLabel: metrics.bestMonthLabel,
      distribution: distribution.items,
      buckets: activityBars,
      sessions: filteredSessions,
      groups,
    });
    const ok = await saveTextReport(`flipclock-relatorio-${dateRange.endKey}.md`, md, [
      { name: 'Relatório Markdown', extensions: ['md'] },
    ]);
    if (ok) showToast('Relatório Markdown salvo!');
  };

  const handleExportJson = async () => {
    setExportMenuOpen(false);
    const json = JSON.stringify(onBuildBackupPayload(), null, 2);
    const ok = await saveTextReport(`flipclock-backup-${todayKey}.json`, json, [
      { name: 'Backup JSON', extensions: ['json'] },
    ]);
    if (ok) showToast('Backup JSON salvo!');
  };

  const handleImportJson = async () => {
    setExportMenuOpen(false);
    const res = await importJsonFilePlatform();
    if (res.ok && res.data && typeof res.data === 'object') {
      onImportBackup(res.data as Partial<PersistedState>);
      showToast('Backup importado e mesclado!');
    } else if (res.error) {
      showToast(res.error);
    }
  };

  return (
    <div className="stats-overlay" role="dialog" aria-label="Estatísticas e Grupos">
      {/* Full-window Header */}
      <header className="stats-overlay-header">
        <div className="stats-header-left">
          <h2>Estatísticas</h2>
          <div className="segmented-glass">
            <button
              type="button"
              className={period === 'today' ? 'is-active' : ''}
              onClick={() => handleSelectPeriod('today')}
            >
              Hoje
            </button>
            <button
              type="button"
              className={period === '7d' ? 'is-active' : ''}
              onClick={() => handleSelectPeriod('7d')}
            >
              7 dias
            </button>
            <button
              type="button"
              className={period === '30d' ? 'is-active' : ''}
              onClick={() => handleSelectPeriod('30d')}
            >
              30 dias
            </button>
            <button
              type="button"
              className={period === '1y' ? 'is-active' : ''}
              onClick={() => handleSelectPeriod('1y')}
            >
              1 ano
            </button>
          </div>
        </div>

        <div className="stats-header-actions">
          {toastMsg && <span className="stats-toast">{toastMsg}</span>}

          <button
            type="button"
            className={`glass-circle-btn ${syncOpen ? 'is-selected' : ''} ${
              syncInfo.connected ? 'is-ambient-on' : ''
            }`}
            onClick={() => setSyncOpen((v) => !v)}
            title={
              syncInfo.connected
                ? 'Sincronização GitHub Gist conectada'
                : 'Configurar sincronização GitHub Gist'
            }
            aria-label="Sincronização"
          >
            {syncing ? (
              <RefreshCw size={15} className="spin-icon" />
            ) : (
              <Cloud size={15} strokeWidth={2.1} />
            )}
          </button>

          <div className="export-menu-wrap" ref={exportMenuRef}>
            <button
              type="button"
              className={`glass-circle-btn ${exportMenuOpen ? 'is-selected' : ''}`}
              onClick={() => setExportMenuOpen((v) => !v)}
              title="Exportar relatório ou backup"
              aria-label="Exportar relatório"
            >
              <Download size={15} strokeWidth={2.1} />
            </button>

            {exportMenuOpen && (
              <div className="export-popover" role="menu">
                <button
                  type="button"
                  className="group-popover-item"
                  onClick={handleExportCsv}
                >
                  <FileSpreadsheet size={13} />
                  <span>Exportar CSV</span>
                </button>
                <button
                  type="button"
                  className="group-popover-item"
                  onClick={handleExportMarkdown}
                >
                  <FileText size={13} />
                  <span>Relatório (.md)</span>
                </button>
                <div className="group-popover-sep" />
                <button
                  type="button"
                  className="group-popover-item"
                  onClick={handleExportJson}
                >
                  <FileJson size={13} />
                  <span>Backup JSON</span>
                </button>
                <button
                  type="button"
                  className="group-popover-item"
                  onClick={handleImportJson}
                >
                  <Upload size={13} />
                  <span>Importar JSON</span>
                </button>
              </div>
            )}
          </div>

          <button
            type="button"
            className="glass-circle-btn"
            onClick={onClose}
            title="Voltar ao relógio (Esc)"
            aria-label="Voltar ao relógio"
          >
            <X size={16} strokeWidth={2.2} />
          </button>
        </div>
      </header>

      <div className="stats-scroll-body">
        {/* Sync configuration sheet */}
        {syncOpen && (
          <SyncSheet
            syncInfo={syncInfo}
            syncing={syncing}
            syncError={syncError}
            onConnect={onConnectSync}
            onSyncNow={onSyncNow}
            onToggleAutoSync={onToggleAutoSync}
            onDisconnect={onDisconnectSync}
          />
        )}

        {/* Time navigation + Group Filter Bar */}
        <div className="group-filter-bar">
          <div className="period-nav-row">
            <button
              type="button"
              className="glass-circle-btn glass-circle-btn--mini"
              onClick={() => setPeriodOffset((o) => o - 1)}
              title="Período anterior"
              aria-label="Período anterior"
            >
              <ChevronLeft size={14} />
            </button>
            <span className="period-range-label">{dateRange.label}</span>
            <button
              type="button"
              className="glass-circle-btn glass-circle-btn--mini"
              disabled={periodOffset >= 0}
              onClick={() => setPeriodOffset((o) => Math.min(0, o + 1))}
              title="Próximo período"
              aria-label="Próximo período"
            >
              <ChevronRight size={14} />
            </button>
            {periodOffset < 0 && (
              <button
                type="button"
                className="glass-pill-btn glass-pill-btn--ghost"
                onClick={() => setPeriodOffset(0)}
              >
                Atual
              </button>
            )}
          </div>

          <div className="group-bar-actions">
            <button
              type="button"
              className="glass-pill-btn glass-pill-btn--ghost"
              onClick={() => {
                setCreatingGroup((v) => !v);
                setManagingGroups(false);
              }}
            >
              <Plus size={13} />
              <span>Grupo</span>
            </button>
            <button
              type="button"
              className={`glass-pill-btn glass-pill-btn--ghost ${managingGroups ? 'is-active-btn' : ''}`}
              onClick={() => {
                setManagingGroups((v) => !v);
                setCreatingGroup(false);
              }}
              title="Gerenciar grupos"
            >
              <SlidersHorizontal size={13} />
            </button>
          </div>
        </div>

        {/* Group Filter Chips */}
        <div className="group-chips-wrap">
          <button
            type="button"
            className={`group-filter-chip ${filterGroupId === 'all' ? 'is-active' : ''}`}
            onClick={() => setFilterGroupId('all')}
          >
            Todos
          </button>

          {groups.map((g) => {
            const isFiltered = filterGroupId === g.id;
            const isCurrent = activeGroupId === g.id;
            return (
              <button
                key={g.id}
                type="button"
                className={`group-filter-chip ${isFiltered ? 'is-active' : ''}`}
                onClick={() => setFilterGroupId(isFiltered ? 'all' : g.id)}
                title={isCurrent ? `${g.name} (ativo no relógio)` : g.name}
              >
                <span className="group-dot" style={{ background: g.color }} />
                <span>{g.name}</span>
                {isCurrent && <span className="group-active-tag">ativo</span>}
              </button>
            );
          })}
        </div>

        {/* Inline New Group Creator */}
        {creatingGroup && (
          <form className="group-editor-card" onSubmit={handleCreateGroup}>
            <div className="group-creator-row">
              <input
                type="text"
                className="glass-input"
                placeholder="Nome do grupo (ex: Faculdade, Projeto X)..."
                value={newGroupName}
                onChange={(e) => setNewGroupName(e.target.value)}
                autoFocus
              />
              <button type="submit" className="glass-pill-btn glass-pill-btn--primary">
                <Check size={14} />
                <span>Criar</span>
              </button>
            </div>
            <div className="color-picker-row">
              {GROUP_COLOR_PALETTE.map((hex) => (
                <button
                  key={hex}
                  type="button"
                  className={`color-swatch-btn ${newGroupColor === hex ? 'is-picked' : ''}`}
                  style={{ background: hex }}
                  onClick={() => setNewGroupColor(hex)}
                  aria-label={`Cor ${hex}`}
                />
              ))}
            </div>
          </form>
        )}

        {/* Inline Group Manager */}
        {managingGroups && (
          <div className="group-editor-card">
            <div className="group-manage-list">
              {groups.map((g) => {
                const isEditing = editingGroupId === g.id;
                const isCurrent = activeGroupId === g.id;
                return (
                  <div key={g.id} className="group-manage-row">
                    <div className="group-manage-left">
                      <span className="group-dot" style={{ background: g.color }} />
                      {isEditing ? (
                        <input
                          type="text"
                          className="glass-input group-inline-input"
                          value={editingName}
                          onChange={(e) => setEditingName(e.target.value)}
                          onKeyDown={(e) => {
                            if (e.key === 'Enter') saveEditGroup(g.id);
                            if (e.key === 'Escape') setEditingGroupId(null);
                          }}
                          autoFocus
                        />
                      ) : (
                        <span className="group-manage-name">{g.name}</span>
                      )}
                    </div>

                    <div className="group-manage-colors">
                      {GROUP_COLOR_PALETTE.map((hex) => (
                        <button
                          key={hex}
                          type="button"
                          className={`color-swatch-mini ${g.color === hex ? 'is-picked' : ''}`}
                          style={{ background: hex }}
                          onClick={() => onUpdateGroup(g.id, { color: hex })}
                        />
                      ))}
                    </div>

                    <div className="group-manage-actions">
                      {!isCurrent && (
                        <button
                          type="button"
                          className="glass-pill-btn glass-pill-btn--ghost"
                          onClick={() => onSelectActiveGroup(g.id)}
                        >
                          Usar
                        </button>
                      )}
                      {isEditing ? (
                        <button
                          type="button"
                          className="subtask-action-btn is-focused"
                          onClick={() => saveEditGroup(g.id)}
                          title="Salvar"
                        >
                          <Check size={13} />
                        </button>
                      ) : (
                        <button
                          type="button"
                          className="subtask-action-btn"
                          onClick={() => startEditGroup(g)}
                          title="Renomear"
                        >
                          <Pencil size={13} />
                        </button>
                      )}
                      {groups.length > 1 && (
                        <button
                          type="button"
                          className="subtask-action-btn subtask-action-btn--danger"
                          onClick={() => {
                            if (filterGroupId === g.id) setFilterGroupId('all');
                            onDeleteGroup(g.id);
                          }}
                          title="Excluir grupo"
                        >
                          <Trash2 size={13} />
                        </button>
                      )}
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        )}

        {/* 4 Rhythm KPIs + Delta vs Previous Period */}
        <div className="stats-kpi-grid">
          <div className="stats-kpi-card">
            <div className="kpi-top">
              <span className="kpi-label">Total</span>
              {metrics.deltaPct !== null && (
                <span
                  className={`kpi-delta ${
                    metrics.deltaPct >= 0 ? 'kpi-delta--up' : 'kpi-delta--down'
                  }`}
                  title="Variação em relação ao período anterior"
                >
                  {metrics.deltaPct >= 0 ? '+' : ''}
                  {metrics.deltaPct}%
                </span>
              )}
            </div>
            <span className="kpi-value">{formatDurationShort(metrics.totalSeconds)}</span>
          </div>
          <div className="stats-kpi-card">
            <span className="kpi-label">Média / dia</span>
            <span className="kpi-value">{formatDurationShort(metrics.avgDailySeconds)}</span>
          </div>
          <div className="stats-kpi-card">
            <span className="kpi-label">Sequência</span>
            <span className="kpi-value">{metrics.streakDays}d</span>
          </div>
          <div className="stats-kpi-card">
            <span className="kpi-label">Melhor turno</span>
            <span className="kpi-value kpi-value--text">{metrics.bestShift}</span>
          </div>
        </div>

        {/* Personal Records Strip */}
        <div className="records-strip">
          <div className="record-pill">
            <span className="record-label">Melhor dia</span>
            <span className="record-val">{metrics.bestDayLabel}</span>
          </div>
          <div className="record-pill">
            <span className="record-label">Dia mais produtivo</span>
            <span className="record-val">{metrics.bestWeekdayLabel}</span>
          </div>
          <div className="record-pill">
            <span className="record-label">Recorde sequência</span>
            <span className="record-val">{metrics.longestStreak}d</span>
          </div>
          <div className="record-pill">
            <span className="record-label">Mês recorde</span>
            <span className="record-val">{metrics.bestMonthLabel}</span>
          </div>
        </div>

        {/* Main Visualizations Row: Stacked Activity Bars + Group Donut */}
        <div className="stats-viz-grid">
          <div className="stats-card">
            <div className="stats-card-title">
              {period === '1y' ? 'Atividade · 12 meses' : 'Atividade'}
            </div>
            <div
              className={`stacked-chart ${period === '30d' ? 'stacked-chart--dense' : ''}`}
            >
              {activityBars.map((bar) => {
                const barHeightPct =
                  bar.totalSeconds > 0
                    ? Math.max(8, Math.round((bar.totalSeconds / maxBarSeconds) * 100))
                    : 0;
                const tooltipLines = bar.segments
                  .map((seg) => `${seg.name}: ${formatDurationShort(seg.seconds)}`)
                  .join(' · ');

                return (
                  <div
                    key={bar.key}
                    className={`stacked-col ${bar.isHighlight ? 'is-today' : ''}`}
                    title={
                      bar.totalSeconds > 0
                        ? `${bar.tooltipTitle} — ${formatDurationShort(bar.totalSeconds)} (${tooltipLines})`
                        : `${bar.tooltipTitle} — 0m`
                    }
                  >
                    <div className="stacked-track">
                      {barHeightPct > 0 && (
                        <div
                          className="stacked-fill-wrap"
                          style={{ height: `${barHeightPct}%` }}
                        >
                          {bar.segments.map((seg) => (
                            <div
                              key={seg.groupId}
                              className="stacked-segment"
                              style={{
                                flexGrow: seg.seconds,
                                background: seg.color,
                              }}
                            />
                          ))}
                        </div>
                      )}
                    </div>
                    <span className="stacked-label">{bar.label}</span>
                  </div>
                );
              })}
            </div>
          </div>

          <div className="stats-card">
            <div className="stats-card-title">Por grupo</div>
            {distribution.total === 0 ? (
              <div className="stats-empty-mini">Sem registros neste período.</div>
            ) : (
              <div className="donut-layout">
                <div className="donut-svg-wrap">
                  <svg viewBox="0 0 100 100" className="donut-svg">
                    <circle
                      cx="50"
                      cy="50"
                      r={donutRadius}
                      className="donut-bg-ring"
                    />
                    {distribution.items.map((item) => {
                      const ratio = item.seconds / distribution.total;
                      const dash = Math.max(1.5, ratio * donutCircumference - 1.2);
                      const gap = donutCircumference - dash;
                      const offset = -donutOffsetAcc;
                      donutOffsetAcc += ratio * donutCircumference;

                      return (
                        <circle
                          key={item.groupId}
                          cx="50"
                          cy="50"
                          r={donutRadius}
                          className="donut-segment"
                          stroke={item.color}
                          strokeDasharray={`${dash} ${gap}`}
                          strokeDashoffset={offset}
                        />
                      );
                    })}
                  </svg>
                  <div className="donut-center">
                    <span>{formatDurationShort(distribution.total)}</span>
                  </div>
                </div>

                <div className="donut-legend">
                  {distribution.items.map((item) => (
                    <button
                      key={item.groupId}
                      type="button"
                      className={`legend-row ${filterGroupId === item.groupId ? 'is-selected' : ''}`}
                      onClick={() =>
                        setFilterGroupId(
                          filterGroupId === item.groupId ? 'all' : item.groupId
                        )
                      }
                    >
                      <span className="group-dot" style={{ background: item.color }} />
                      <span className="legend-name">{item.name}</span>
                      <span className="legend-val">
                        {formatDurationShort(item.seconds)} · {item.pct}%
                      </span>
                    </button>
                  ))}
                </div>
              </div>
            )}
          </div>
        </div>

        {/* Bottom Row: 30-day or 52-week Annual Heatmap + Recent Sessions */}
        <div className={`stats-bottom-grid ${period === '1y' ? 'stats-bottom-grid--annual' : ''}`}>
          <div className="stats-card">
            <div className="stats-card-title">
              {period === '1y' ? 'Constância · 52 semanas' : 'Constância · 30 dias'}
            </div>
            {period === '1y' ? (
              <div className="annual-heatmap-scroll">
                <div className="annual-heatmap-grid">
                  {heatmapData.map((cell) => (
                    <div
                      key={cell.key}
                      className={`heatmap-cell annual-cell level-${cell.level} ${
                        cell.isToday ? 'is-today' : ''
                      }`}
                      title={`${cell.label}: ${formatDurationShort(cell.seconds)}`}
                    />
                  ))}
                </div>
              </div>
            ) : (
              <div className="heatmap-grid">
                {heatmapData.map((cell) => (
                  <div
                    key={cell.key}
                    className={`heatmap-cell level-${cell.level} ${
                      cell.isToday ? 'is-today' : ''
                    }`}
                    title={`${cell.label}: ${formatDurationShort(cell.seconds)}`}
                  />
                ))}
              </div>
            )}
          </div>

          <div className="stats-card">
            <div className="stats-card-title">Sessões recentes</div>
            {filteredSessions.length === 0 ? (
              <div className="stats-empty-mini">
                Sem sessões registradas neste período.
              </div>
            ) : (
              <div className="sessions-list">
                {filteredSessions.slice(0, 18).map((sess) => {
                  const g = resolveGroup(sess.groupId);
                  const isLive = sess.id === 'live-draft';
                  const isEditingThis = editingSessionId === sess.id;
                  return (
                    <div key={sess.id} className="session-row">
                      <span className="group-dot" style={{ background: g.color }} />
                      <div className="session-main-col">
                        <span className="session-group">{g.name}</span>
                        {isEditingThis ? (
                          <input
                            type="text"
                            className="glass-input session-note-input"
                            placeholder="Nota da sessão..."
                            maxLength={80}
                            value={editingSessionNote}
                            onChange={(e) => setEditingSessionNote(e.target.value)}
                            onBlur={() => {
                              onUpdateSessionNote(sess.id, editingSessionNote);
                              setEditingSessionId(null);
                            }}
                            onKeyDown={(e) => {
                              if (e.key === 'Enter') {
                                onUpdateSessionNote(sess.id, editingSessionNote);
                                setEditingSessionId(null);
                              } else if (e.key === 'Escape') {
                                setEditingSessionId(null);
                              }
                            }}
                            autoFocus
                          />
                        ) : sess.note ? (
                          <span
                            className="session-note-text"
                            title={sess.note}
                            onClick={() => {
                              if (!isLive) {
                                setEditingSessionId(sess.id);
                                setEditingSessionNote(sess.note ?? '');
                              }
                            }}
                          >
                            {sess.note}
                          </span>
                        ) : null}
                      </div>
                      <span className="session-time">
                        {isLive ? 'Em andamento' : formatSessionTime(sess.startedAt, todayKey)}
                      </span>
                      <span className="session-dur">
                        {formatDurationShort(sess.durationSeconds)}
                      </span>
                      {!isLive && (
                        <>
                          <button
                            type="button"
                            className="session-note-btn"
                            onClick={() => {
                              setEditingSessionId(sess.id);
                              setEditingSessionNote(sess.note ?? '');
                            }}
                            title={sess.note ? 'Editar nota' : 'Adicionar nota'}
                            aria-label="Nota da sessão"
                          >
                            <Pencil size={11} />
                          </button>
                          <button
                            type="button"
                            className="session-del-btn"
                            onClick={() => onDeleteSession(sess.id)}
                            title="Excluir sessão"
                            aria-label="Excluir sessão"
                          >
                            <Trash2 size={12} />
                          </button>
                        </>
                      )}
                    </div>
                  );
                })}
              </div>
            )}
          </div>
        </div>
      </div>
    </div>
  );
};
