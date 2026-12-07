import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/flipclock_models.dart';

String _csvEscape(String value) {
  if (RegExp(r'[",\n\r]').hasMatch(value)) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

String _formatTimeHHMM(int ts) {
  final d = DateTime.fromMillisecondsSinceEpoch(ts);
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

/// Builds a UTF-8 BOM CSV spreadsheet matching FlipClock v2.1.0's exact columns.
String buildCsvReport(List<FocusSession> sessions, List<FocusGroup> groups) {
  final groupMap = {for (final g in groups) g.id: g.name};
  const header =
      'data,inicio,fim,grupo,modo,duracao_segundos,duracao_minutos,nota';

  final sorted = sessions.where((s) => s.id != 'live-draft').toList()
    ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  final rows = sorted.map((s) {
    final groupName = groupMap[s.groupId] ?? 'Outro';
    final mins = (s.durationSeconds / 60.0).toStringAsFixed(2);
    return [
      s.dateKey,
      _formatTimeHHMM(s.startedAt),
      _formatTimeHHMM(s.endedAt),
      _csvEscape(groupName),
      s.mode.name,
      s.durationSeconds.toString(),
      mins,
      _csvEscape(s.note ?? ''),
    ].join(',');
  });

  return '\uFEFF${[header, ...rows].join('\n')}\n';
}

/// Builds a Markdown report matching FlipClock v2.1.0's `buildMarkdownReport`.
String buildMarkdownReport({
  required String rangeLabel,
  required String filterLabel,
  required int totalSeconds,
  required int avgDailySeconds,
  required int streakDays,
  required String bestShift,
  required String bestWeekdayLabel,
  required int? deltaPct,
  required String bestDayLabel,
  required int longestStreak,
  required String bestMonthLabel,
  required List<({String name, int seconds, int pct})> distribution,
  required List<({String tooltipTitle, int totalSeconds})> buckets,
  required List<FocusSession> sessions,
  required List<FocusGroup> groups,
}) {
  final now = DateTime.now();
  final generatedAt =
      '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} '
      '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  final deltaText = deltaPct == null
      ? '—'
      : '${deltaPct >= 0 ? '+' : ''}$deltaPct% vs. período anterior';

  final lines = <String>[
    '# Relatório FlipClock — $rangeLabel',
    '',
    '- **Filtro:** $filterLabel',
    '- **Gerado em:** $generatedAt',
    '',
    '## Resumo do Período',
    '',
    '| Métrica | Valor |',
    '| --- | --- |',
    '| Total focado | **${formatDurationShort(totalSeconds)}** ($deltaText) |',
    '| Média por dia ativo | ${formatDurationShort(avgDailySeconds)} |',
    '| Sequência atual | ${streakDays}d |',
    '| Melhor turno | $bestShift |',
    '| Dia mais produtivo | $bestWeekdayLabel |',
    '| Melhor dia (histórico) | $bestDayLabel |',
    '| Recorde de sequência | ${longestStreak}d |',
    '| Mês recorde | $bestMonthLabel |',
    '',
    '## Distribuição por Grupo',
    '',
  ];

  if (distribution.isEmpty) {
    lines.addAll(['_Sem sessões registradas neste período._', '']);
  } else {
    lines.addAll(['| Grupo | Tempo | Participação |', '| --- | --- | --- |']);
    for (final item in distribution) {
      lines.add(
        '| ${item.name} | ${formatDurationShort(item.seconds)} | ${item.pct}% |',
      );
    }
    lines.add('');
  }

  lines.addAll(['## Linha do Tempo', '']);
  final nonZeroBuckets = buckets.where((b) => b.totalSeconds > 0).toList();
  if (nonZeroBuckets.isEmpty) {
    lines.addAll(['_Sem registros no recorte selecionado._', '']);
  } else {
    lines.addAll(['| Período | Total |', '| --- | --- |']);
    for (final b in nonZeroBuckets) {
      lines.add(
        '| ${b.tooltipTitle} | ${formatDurationShort(b.totalSeconds)} |',
      );
    }
    lines.add('');
  }

  final notedSessions = sessions
      .where(
        (s) => s.id != 'live-draft' && s.note != null && s.note!.trim().isNotEmpty,
      )
      .toList();
  if (notedSessions.isNotEmpty) {
    final groupMap = {for (final g in groups) g.id: g.name};
    lines.addAll([
      '## Notas de Sessões',
      '',
      '| Data | Grupo | Duração | Nota |',
      '| --- | --- | --- | --- |',
    ]);
    for (final s in notedSessions.take(50)) {
      final gName = groupMap[s.groupId] ?? 'Outro';
      lines.add(
        '| ${s.dateKey} ${_formatTimeHHMM(s.startedAt)} | $gName | ${formatDurationShort(s.durationSeconds)} | ${s.note} |',
      );
    }
    lines.add('');
  }

  return lines.join('\n');
}

/// Saves a text report/backup natively:
/// - Desktop (Linux/Windows/macOS): native OS Save dialog via `FilePicker.saveFile`
/// - Mobile (Android/iOS): writes to temp cache and opens native Share sheet
Future<bool> saveTextReportPlatform({
  required String fileName,
  required String content,
  required String extension,
  required String mimeType,
}) async {
  try {
    final bytes = Uint8List.fromList(utf8.encode(content));
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      final dir = await getTemporaryDirectory();
      final outFile = File('${dir.path}/$fileName');
      await outFile.writeAsBytes(bytes, flush: true);
      final res = await SharePlus.instance.share(
        ShareParams(
          files: [XFile(outFile.path, mimeType: mimeType, name: fileName)],
          title: fileName,
        ),
      );
      return res.status != ShareResultStatus.dismissed;
    }

    final uri = await FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
      dialogTitle: 'Salvar relatório',
      allowedExtensions: [extension],
    );
    return uri != null;
  } catch (_) {
    return false;
  }
}

/// Opens a native file chooser to import a JSON backup file.
Future<({bool ok, Map<String, dynamic>? data, String? error})>
importJsonBackupPlatform() async {
  try {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Importar backup JSON do FlipClock',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (picked == null) {
      return (ok: false, data: null, error: null);
    }

    final bytes = await picked.readAsBytes();
    final raw = utf8.decode(bytes);

    final parsed = jsonDecode(raw);
    if (parsed is! Map<String, dynamic>) {
      return (ok: false, data: null, error: 'Arquivo JSON inválido.');
    }
    return (ok: true, data: parsed, error: null);
  } catch (_) {
    return (ok: false, data: null, error: 'Arquivo JSON inválido.');
  }
}
