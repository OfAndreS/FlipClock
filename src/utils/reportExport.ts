import { formatDurationShort } from '../hooks/useFlipClockEngine';
import { FocusGroup, FocusSession } from '../types/app';

function csvEscape(value: string): string {
  if (/[",\n\r]/.test(value)) {
    return `"${value.replace(/"/g, '""')}"`;
  }
  return value;
}

function formatTimeHHMM(ts: number): string {
  const d = new Date(ts);
  return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
}

export function buildCsvReport(sessions: FocusSession[], groups: FocusGroup[]): string {
  const groupMap = new Map(groups.map((g) => [g.id, g.name]));
  const header = 'data,inicio,fim,grupo,modo,duracao_segundos,duracao_minutos,nota';

  const rows = [...sessions]
    .filter((s) => s.id !== 'live-draft')
    .sort((a, b) => a.startedAt - b.startedAt)
    .map((s) => {
      const groupName = groupMap.get(s.groupId) ?? 'Outro';
      const mins = (s.durationSeconds / 60).toFixed(2);
      return [
        s.dateKey,
        formatTimeHHMM(s.startedAt),
        formatTimeHHMM(s.endedAt),
        csvEscape(groupName),
        s.mode,
        String(s.durationSeconds),
        mins,
        csvEscape(s.note ?? ''),
      ].join(',');
    });

  // UTF-8 BOM for clean accent rendering in Excel / LibreOffice on Windows & Linux
  return `\uFEFF${[header, ...rows].join('\n')}\n`;
}

export function buildMarkdownReport(params: {
  rangeLabel: string;
  filterLabel: string;
  totalSeconds: number;
  avgDailySeconds: number;
  streakDays: number;
  bestShift: string;
  bestWeekdayLabel: string;
  deltaPct: number | null;
  bestDayLabel: string;
  longestStreak: number;
  bestMonthLabel: string;
  distribution: Array<{ name: string; seconds: number; pct: number }>;
  buckets: Array<{ tooltipTitle: string; totalSeconds: number }>;
  sessions: FocusSession[];
  groups: FocusGroup[];
}): string {
  const generatedAt = new Date().toLocaleString('pt-BR');
  const deltaText =
    params.deltaPct === null
      ? '—'
      : `${params.deltaPct >= 0 ? '+' : ''}${params.deltaPct}% vs. período anterior`;

  const lines: string[] = [
    `# Relatório FlipClock — ${params.rangeLabel}`,
    '',
    `- **Filtro:** ${params.filterLabel}`,
    `- **Gerado em:** ${generatedAt}`,
    '',
    '## Resumo do Período',
    '',
    '| Métrica | Valor |',
    '| --- | --- |',
    `| Total focado | **${formatDurationShort(params.totalSeconds)}** (${deltaText}) |`,
    `| Média por dia ativo | ${formatDurationShort(params.avgDailySeconds)} |`,
    `| Sequência atual | ${params.streakDays}d |`,
    `| Melhor turno | ${params.bestShift} |`,
    `| Dia mais produtivo | ${params.bestWeekdayLabel} |`,
    `| Melhor dia (histórico) | ${params.bestDayLabel} |`,
    `| Recorde de sequência | ${params.longestStreak}d |`,
    `| Mês recorde | ${params.bestMonthLabel} |`,
    '',
    '## Distribuição por Grupo',
    '',
  ];

  if (params.distribution.length === 0) {
    lines.push('_Sem sessões registradas neste período._', '');
  } else {
    lines.push('| Grupo | Tempo | Participação |', '| --- | --- | --- |');
    for (const item of params.distribution) {
      lines.push(`| ${item.name} | ${formatDurationShort(item.seconds)} | ${item.pct}% |`);
    }
    lines.push('');
  }

  lines.push('## Linha do Tempo', '');
  const nonZeroBuckets = params.buckets.filter((b) => b.totalSeconds > 0);
  if (nonZeroBuckets.length === 0) {
    lines.push('_Sem registros no recorte selecionado._', '');
  } else {
    lines.push('| Período | Total |', '| --- | --- |');
    for (const b of nonZeroBuckets) {
      lines.push(`| ${b.tooltipTitle} | ${formatDurationShort(b.totalSeconds)} |`);
    }
    lines.push('');
  }

  const notedSessions = params.sessions.filter(
    (s) => s.id !== 'live-draft' && Boolean(s.note && s.note.trim())
  );
  if (notedSessions.length > 0) {
    const groupMap = new Map(params.groups.map((g) => [g.id, g.name]));
    lines.push('## Notas de Sessões', '', '| Data | Grupo | Duração | Nota |', '| --- | --- | --- | --- |');
    for (const s of notedSessions.slice(0, 50)) {
      const gName = groupMap.get(s.groupId) ?? 'Outro';
      lines.push(
        `| ${s.dateKey} ${formatTimeHHMM(s.startedAt)} | ${gName} | ${formatDurationShort(s.durationSeconds)} | ${s.note} |`
      );
    }
    lines.push('');
  }

  return lines.join('\n');
}

export async function saveTextReport(
  defaultName: string,
  content: string,
  filters: Array<{ name: string; extensions: string[] }>
): Promise<boolean> {
  if (window.flipClockAPI) {
    const res = await window.flipClockAPI.saveTextFile({
      defaultName,
      content,
      filters,
    });
    return Boolean(res.saved);
  }

  const blob = new Blob([content], { type: 'text/plain;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = defaultName;
  a.click();
  URL.revokeObjectURL(url);
  return true;
}
