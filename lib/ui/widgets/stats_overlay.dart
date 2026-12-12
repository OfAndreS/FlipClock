import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';
import '../../core/models/flipclock_models.dart';
import '../../core/theme/glass_palette.dart';
import '../../core/utils/report_export.dart';
import 'glass_switch.dart';
import 'sync_sheet.dart';

const _weekdaysShort = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
const _weekdaysFull = [
  'Domingo',
  'Segunda',
  'Terça',
  'Quarta',
  'Quinta',
  'Sexta',
  'Sábado',
];
const _monthsShort = [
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
const _archivedGroup = FocusGroup(
  id: '__archived',
  name: 'Outro',
  colorHex: 0xFF7C8AA3,
);

/// Full-window Liquid Glass Statistics, Group Manager, Export/Import &
/// GitHub Gist Sync overlay matching `StatsOverlay.tsx` + `liquid-glass.css`.
class StatsOverlay extends StatefulWidget {
  const StatsOverlay({
    super.key,
    required this.isDesktop,
    required this.groups,
    required this.activeGroupId,
    required this.sessions,
    required this.syncInfo,
    required this.syncing,
    required this.syncError,
    required this.palette,
    required this.performanceMode,
    required this.onClose,
    required this.onSelectActiveGroup,
    required this.onAddGroup,
    required this.onUpdateGroup,
    required this.onDeleteGroup,
    required this.onDeleteSession,
    required this.onUpdateSessionNote,
    required this.onConnectSync,
    required this.onSyncNow,
    required this.onToggleAutoSync,
    required this.onDisconnectSync,
    required this.onBuildBackupPayload,
    required this.onImportBackup,
  });

  final bool isDesktop;
  final List<FocusGroup> groups;
  final String activeGroupId;
  final List<FocusSession> sessions;
  final SyncStatusInfo syncInfo;
  final bool syncing;
  final String? syncError;
  final GlassPalette palette;
  final PerformanceMode performanceMode;
  final VoidCallback onClose;
  final ValueChanged<String> onSelectActiveGroup;
  final void Function(String name, int colorHex) onAddGroup;
  final void Function(String id, {String? name, int? colorHex}) onUpdateGroup;
  final ValueChanged<String> onDeleteGroup;
  final ValueChanged<String> onDeleteSession;
  final void Function(String sessionId, String note) onUpdateSessionNote;
  final Future<bool> Function(String token, {String? gistId}) onConnectSync;
  final Future<bool> Function() onSyncNow;
  final Future<void> Function(bool enabled) onToggleAutoSync;
  final Future<void> Function() onDisconnectSync;
  final Map<String, dynamic> Function() onBuildBackupPayload;
  final ValueChanged<Map<String, dynamic>> onImportBackup;

  @override
  State<StatsOverlay> createState() => _StatsOverlayState();
}

class _StatsOverlayState extends State<StatsOverlay> {
  StatsPeriod _period = StatsPeriod.days7;
  int _periodOffset = 0;
  String _filterGroupId = 'all';

  bool _creatingGroup = false;
  bool _managingGroups = false;
  bool _syncOpen = false;
  String? _toastMsg;
  Timer? _toastTimer;

  final TextEditingController _newGroupCtrl = TextEditingController();
  int _newGroupColor = groupColorPalette.first;

  String? _editingGroupId;
  final TextEditingController _editGroupCtrl = TextEditingController();

  String? _editingSessionId;
  final TextEditingController _editSessionNoteCtrl = TextEditingController();

  String? _selectedBarKey;
  String? _selectedHeatmapKey;

  @override
  void dispose() {
    _toastTimer?.cancel();
    _newGroupCtrl.dispose();
    _editGroupCtrl.dispose();
    _editSessionNoteCtrl.dispose();
    super.dispose();
  }

  void _showToast(String msg) {
    _toastTimer?.cancel();
    setState(() => _toastMsg = msg);
    _toastTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted && _toastMsg == msg) {
        setState(() => _toastMsg = null);
      }
    });
  }

  FocusGroup _resolveGroup(String groupId) {
    for (final g in widget.groups) {
      if (g.id == groupId) return g;
    }
    return _archivedGroup;
  }

  static String _formatDayMonth(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  static String _formatSessionTime(int ts, String todayKey) {
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    final key = getDateKey(d);
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    if (key == todayKey) return 'Hoje · $hh:$mm';
    return '${_formatDayMonth(d)} · $hh:$mm';
  }

  static DateTime _addDays(DateTime base, int days) =>
      DateTime(base.year, base.month, base.day + days);

  _DateRange _computeDateRange(DateTime today) {
    if (_period == StatsPeriod.today) {
      final target = _addDays(today, _periodOffset);
      final prev = _addDays(target, -1);
      final key = getDateKey(target);
      final label = _periodOffset == 0
          ? 'Hoje'
          : _periodOffset == -1
          ? 'Ontem'
          : '${_formatDayMonth(target)}/${target.year}';
      return _DateRange(
        startDate: target,
        endDate: target,
        startKey: key,
        endKey: key,
        prevStartKey: getDateKey(prev),
        prevEndKey: getDateKey(prev),
        label: label,
      );
    }

    if (_period == StatsPeriod.days7 || _period == StatsPeriod.days30) {
      final span = _period == StatsPeriod.days7 ? 7 : 30;
      final end = _addDays(today, _periodOffset * span);
      final start = _addDays(end, -(span - 1));
      final prevEnd = _addDays(start, -1);
      final prevStart = _addDays(prevEnd, -(span - 1));
      return _DateRange(
        startDate: start,
        endDate: end,
        startKey: getDateKey(start),
        endKey: getDateKey(end),
        prevStartKey: getDateKey(prevStart),
        prevEndKey: getDateKey(prevEnd),
        label: '${_formatDayMonth(start)} – ${_formatDayMonth(end)}',
      );
    }

    // 1y: 12 calendar months ending at (today month + periodOffset * 12)
    final endMonthDate = DateTime(
      today.year + _periodOffset,
      today.month + 1,
      0,
    );
    final clampedEnd = _periodOffset == 0 ? today : endMonthDate;
    final startMonthDate = DateTime(clampedEnd.year, clampedEnd.month - 11, 1);
    final prevEndDate = DateTime(startMonthDate.year, startMonthDate.month, 0);
    final prevStartDate = DateTime(prevEndDate.year, prevEndDate.month - 11, 1);

    final startLbl =
        '${_monthsShort[startMonthDate.month - 1]}/${(startMonthDate.year % 100).toString().padLeft(2, '0')}';
    final endLbl =
        '${_monthsShort[clampedEnd.month - 1]}/${(clampedEnd.year % 100).toString().padLeft(2, '0')}';

    return _DateRange(
      startDate: startMonthDate,
      endDate: clampedEnd,
      startKey: getDateKey(startMonthDate),
      endKey: getDateKey(clampedEnd),
      prevStartKey: getDateKey(prevStartDate),
      prevEndKey: getDateKey(prevEndDate),
      label: '$startLbl – $endLbl',
    );
  }

  _StatsMetrics _computeMetrics({
    required List<FocusSession> filtered,
    required List<FocusSession> filteredPrev,
    required DateTime today,
    required String todayKey,
  }) {
    final totalSeconds = filtered.fold<int>(
      0,
      (acc, s) => acc + s.durationSeconds,
    );
    final prevTotalSeconds = filteredPrev.fold<int>(
      0,
      (acc, s) => acc + s.durationSeconds,
    );

    int? deltaPct;
    if (prevTotalSeconds > 0) {
      deltaPct = (((totalSeconds - prevTotalSeconds) / prevTotalSeconds) * 100)
          .round();
    } else if (totalSeconds > 0) {
      deltaPct = 100;
    }

    final activeDays = filtered.map((s) => s.dateKey).toSet();
    final avgDailySeconds = (totalSeconds / math.max(1, activeDays.length))
        .round();

    final allFiltered = _filterGroupId == 'all'
        ? widget.sessions
        : widget.sessions.where((s) => s.groupId == _filterGroupId).toList();

    final dayTotals = <String, int>{};
    final monthTotals = <String, int>{};
    for (final s in allFiltered) {
      dayTotals[s.dateKey] = (dayTotals[s.dateKey] ?? 0) + s.durationSeconds;
      if (s.dateKey.length >= 7) {
        final mk = s.dateKey.substring(0, 7);
        monthTotals[mk] = (monthTotals[mk] ?? 0) + s.durationSeconds;
      }
    }

    // Current streak
    var streakDays = 0;
    final todayTotal = dayTotals[todayKey] ?? 0;
    final startOffset = todayTotal >= 60 ? 0 : 1;
    for (var offset = startOffset; offset < 400; offset++) {
      final d = _addDays(today, -offset);
      if ((dayTotals[getDateKey(d)] ?? 0) >= 60) {
        streakDays++;
      } else {
        break;
      }
    }

    // Longest streak record
    final qualifyingDays =
        dayTotals.entries
            .where((e) => e.value >= 60)
            .map((e) => e.key)
            .toList()
          ..sort();
    var longestStreak = 0;
    var runningStreak = 0;
    DateTime? prevDate;
    for (final key in qualifyingDays) {
      final parsed = DateTime.tryParse('${key}T12:00:00');
      if (parsed == null) continue;
      if (prevDate != null && parsed.difference(prevDate).inDays == 1) {
        runningStreak++;
      } else {
        runningStreak = 1;
      }
      if (runningStreak > longestStreak) longestStreak = runningStreak;
      prevDate = parsed;
    }

    // Best day
    var bestDayKey = '';
    var bestDaySec = 0;
    for (final e in dayTotals.entries) {
      if (e.value > bestDaySec) {
        bestDaySec = e.value;
        bestDayKey = e.key;
      }
    }
    final bestDayLabel = (bestDaySec > 0 && bestDayKey.length >= 10)
        ? '${formatDurationShort(bestDaySec)} · ${bestDayKey.substring(8, 10)}/${bestDayKey.substring(5, 7)}'
        : '—';

    // Best month
    var bestMonthKey = '';
    var bestMonthSec = 0;
    for (final e in monthTotals.entries) {
      if (e.value > bestMonthSec) {
        bestMonthSec = e.value;
        bestMonthKey = e.key;
      }
    }
    var bestMonthLabel = '—';
    if (bestMonthSec > 0 && bestMonthKey.contains('-')) {
      final parts = bestMonthKey.split('-');
      final yr = parts[0];
      final moIdx = ((int.tryParse(parts[1]) ?? 1) - 1).clamp(0, 11);
      bestMonthLabel =
          '${formatDurationShort(bestMonthSec)} · ${_monthsShort[moIdx]}/${yr.substring(yr.length - 2)}';
    }

    // Best shift
    final shifts = {'Manhã': 0, 'Tarde': 0, 'Noite': 0};
    for (final s in filtered) {
      final hr = DateTime.fromMillisecondsSinceEpoch(s.startedAt).hour;
      if (hr >= 5 && hr < 12) {
        shifts['Manhã'] = shifts['Manhã']! + s.durationSeconds;
      } else if (hr >= 12 && hr < 18) {
        shifts['Tarde'] = shifts['Tarde']! + s.durationSeconds;
      } else {
        shifts['Noite'] = shifts['Noite']! + s.durationSeconds;
      }
    }
    var bestShift = '—';
    var bestShiftSec = 0;
    for (final e in shifts.entries) {
      if (e.value > bestShiftSec) {
        bestShiftSec = e.value;
        bestShift = e.key;
      }
    }

    // Most productive weekday
    final weekdayTotals = List<int>.filled(7, 0);
    final weekdaySource = filtered.isNotEmpty ? filtered : allFiltered;
    for (final s in weekdaySource) {
      final dt = DateTime.tryParse('${s.dateKey}T12:00:00');
      if (dt != null) {
        final dow = dt.weekday % 7;
        weekdayTotals[dow] += s.durationSeconds;
      }
    }
    var bestDow = -1;
    var bestDowSec = 0;
    for (var i = 0; i < 7; i++) {
      if (weekdayTotals[i] > bestDowSec) {
        bestDowSec = weekdayTotals[i];
        bestDow = i;
      }
    }
    final bestWeekdayLabel = bestDow >= 0 ? _weekdaysFull[bestDow] : '—';

    return _StatsMetrics(
      totalSeconds: totalSeconds,
      deltaPct: deltaPct,
      avgDailySeconds: avgDailySeconds,
      streakDays: streakDays,
      longestStreak: longestStreak,
      bestDayLabel: bestDayLabel,
      bestMonthLabel: bestMonthLabel,
      bestWeekdayLabel: bestWeekdayLabel,
      bestShift: bestShift,
    );
  }

  List<_BarBucket> _computeActivityBars({
    required _DateRange range,
    required List<FocusSession> filtered,
    required DateTime today,
    required String todayKey,
  }) {
    List<_BarSegment> buildSegments(List<FocusSession> list) {
      final byGroup = <String, int>{};
      for (final s in list) {
        byGroup[s.groupId] = (byGroup[s.groupId] ?? 0) + s.durationSeconds;
      }
      final segs = byGroup.entries.map((e) {
        final g = _resolveGroup(e.key);
        return _BarSegment(
          groupId: e.key,
          colorHex: g.colorHex,
          name: g.name,
          seconds: e.value,
        );
      }).toList()..sort((a, b) => b.seconds.compareTo(a.seconds));
      return segs;
    }

    if (_period == StatsPeriod.today) {
      final slots = <_BarBucket>[];
      for (var h = 0; h < 24; h += 3) {
        final list = filtered.where((s) {
          final hr = DateTime.fromMillisecondsSinceEpoch(s.startedAt).hour;
          return hr >= h && hr < h + 3;
        }).toList();
        final total = list.fold<int>(0, (acc, s) => acc + s.durationSeconds);
        slots.add(
          _BarBucket(
            key: 'h-$h',
            label: '${h.toString().padLeft(2, '0')}h',
            tooltipTitle:
                '${h.toString().padLeft(2, '0')}h–${(h + 3).toString().padLeft(2, '0')}h',
            totalSeconds: total,
            isHighlight:
                _periodOffset == 0 && today.hour >= h && today.hour < h + 3,
            segments: buildSegments(list),
          ),
        );
      }
      return slots;
    }

    if (_period == StatsPeriod.year1) {
      final months = <_BarBucket>[];
      final currentMonthKey = todayKey.substring(0, 7);
      for (var i = 0; i < 12; i++) {
        final d = DateTime(range.startDate.year, range.startDate.month + i, 1);
        final monthKey = '${d.year}-${d.month.toString().padLeft(2, '0')}';
        final list = filtered
            .where((s) => s.dateKey.startsWith(monthKey))
            .toList();
        final total = list.fold<int>(0, (acc, s) => acc + s.durationSeconds);
        months.add(
          _BarBucket(
            key: monthKey,
            label: _monthsShort[d.month - 1],
            tooltipTitle: '${_monthsShort[d.month - 1]} ${d.year}',
            totalSeconds: total,
            isHighlight: monthKey == currentMonthKey,
            segments: buildSegments(list),
          ),
        );
      }
      return months;
    }

    final daysCount = _period == StatsPeriod.days7 ? 7 : 30;
    final result = <_BarBucket>[];
    for (var i = 0; i < daysCount; i++) {
      final d = _addDays(range.startDate, i);
      final key = getDateKey(d);
      final list = filtered.where((s) => s.dateKey == key).toList();
      final total = list.fold<int>(0, (acc, s) => acc + s.durationSeconds);
      final dow = d.weekday % 7;
      result.add(
        _BarBucket(
          key: key,
          label: _period == StatsPeriod.days7
              ? _weekdaysShort[dow]
              : (i % 5 == 0 || i == daysCount - 1)
              ? d.day.toString().padLeft(2, '0')
              : '',
          tooltipTitle: '${_weekdaysShort[dow]} ${_formatDayMonth(d)}',
          totalSeconds: total,
          isHighlight: key == todayKey,
          segments: buildSegments(list),
        ),
      );
    }
    return result;
  }

  ({int total, List<_DistributionItem> items}) _computeDistribution(
    List<FocusSession> periodSessions,
  ) {
    final byGroup = <String, int>{};
    for (final s in periodSessions) {
      byGroup[s.groupId] = (byGroup[s.groupId] ?? 0) + s.durationSeconds;
    }
    final total = byGroup.values.fold<int>(0, (a, b) => a + b);
    final items = byGroup.entries.map((e) {
      final g = _resolveGroup(e.key);
      return _DistributionItem(
        groupId: e.key,
        name: g.name,
        colorHex: g.colorHex,
        seconds: e.value,
        pct: total > 0 ? ((e.value / total) * 100).round() : 0,
      );
    }).toList()..sort((a, b) => b.seconds.compareTo(a.seconds));
    return (total: total, items: items);
  }

  List<_HeatmapCell> _computeHeatmap({
    required _DateRange range,
    required String todayKey,
  }) {
    final allFiltered = _filterGroupId == 'all'
        ? widget.sessions
        : widget.sessions.where((s) => s.groupId == _filterGroupId);
    final dayTotals = <String, int>{};
    for (final s in allFiltered) {
      dayTotals[s.dateKey] = (dayTotals[s.dateKey] ?? 0) + s.durationSeconds;
    }

    final totalDays = _period == StatsPeriod.year1 ? 364 : 30;
    final raw = <({String key, String label, int seconds, bool isToday})>[];
    var maxDay = 0;
    for (var offset = totalDays - 1; offset >= 0; offset--) {
      final d = _addDays(range.endDate, -offset);
      final key = getDateKey(d);
      final sec = dayTotals[key] ?? 0;
      if (sec > maxDay) maxDay = sec;
      raw.add((
        key: key,
        label:
            '${_formatDayMonth(d)}/${(d.year % 100).toString().padLeft(2, '0')}',
        seconds: sec,
        isToday: key == todayKey,
      ));
    }

    return raw.map((item) {
      var level = 0;
      if (item.seconds > 0 && maxDay > 0) {
        final ratio = item.seconds / maxDay;
        if (ratio >= 0.75) {
          level = 4;
        } else if (ratio >= 0.45) {
          level = 3;
        } else if (ratio >= 0.2) {
          level = 2;
        } else {
          level = 1;
        }
      }
      return _HeatmapCell(
        key: item.key,
        label: item.label,
        seconds: item.seconds,
        isToday: item.isToday,
        level: level,
      );
    }).toList();
  }

  void _handleCreateGroup() {
    final clean = _newGroupCtrl.text.trim();
    if (clean.isEmpty) return;
    widget.onAddGroup(clean, _newGroupColor);
    _newGroupCtrl.clear();
    setState(() {
      _newGroupColor =
          groupColorPalette[(widget.groups.length + 1) %
              groupColorPalette.length];
      _creatingGroup = false;
    });
  }

  void _saveEditGroup(String groupId) {
    final clean = _editGroupCtrl.text.trim();
    if (clean.isNotEmpty) {
      widget.onUpdateGroup(groupId, name: clean);
    }
    setState(() => _editingGroupId = null);
  }

  Future<void> _handleExportAction(
    String action, {
    required _DateRange range,
    required _StatsMetrics metrics,
    required List<FocusSession> filtered,
    required List<_DistributionItem> distItems,
    required List<_BarBucket> bars,
    required String todayKey,
  }) async {
    if (action == 'csv') {
      final csv = buildCsvReport(filtered, widget.groups);
      final periodCode = switch (_period) {
        StatsPeriod.today => 'today',
        StatsPeriod.days7 => '7d',
        StatsPeriod.days30 => '30d',
        StatsPeriod.year1 => '1y',
      };
      final ok = await saveTextReportPlatform(
        fileName: 'flipclock-$periodCode-${range.endKey}.csv',
        content: csv,
        extension: 'csv',
        mimeType: 'text/csv',
      );
      if (!mounted) return;
      if (ok) _showToast('Relatório CSV salvo!');
    } else if (action == 'md') {
      final filterLabel = _filterGroupId == 'all'
          ? 'Todos os grupos'
          : _resolveGroup(_filterGroupId).name;
      final md = buildMarkdownReport(
        rangeLabel: range.label,
        filterLabel: filterLabel,
        totalSeconds: metrics.totalSeconds,
        avgDailySeconds: metrics.avgDailySeconds,
        streakDays: metrics.streakDays,
        bestShift: metrics.bestShift,
        bestWeekdayLabel: metrics.bestWeekdayLabel,
        deltaPct: metrics.deltaPct,
        bestDayLabel: metrics.bestDayLabel,
        longestStreak: metrics.longestStreak,
        bestMonthLabel: metrics.bestMonthLabel,
        distribution: distItems
            .map((d) => (name: d.name, seconds: d.seconds, pct: d.pct))
            .toList(),
        buckets: bars
            .map(
              (b) => (tooltipTitle: b.tooltipTitle, totalSeconds: b.totalSeconds),
            )
            .toList(),
        sessions: filtered,
        groups: widget.groups,
      );
      final ok = await saveTextReportPlatform(
        fileName: 'flipclock-relatorio-${range.endKey}.md',
        content: md,
        extension: 'md',
        mimeType: 'text/markdown',
      );
      if (!mounted) return;
      if (ok) _showToast('Relatório Markdown salvo!');
    } else if (action == 'json') {
      final jsonStr = const JsonEncoder.withIndent(
        '  ',
      ).convert(widget.onBuildBackupPayload());
      final ok = await saveTextReportPlatform(
        fileName: 'flipclock-backup-$todayKey.json',
        content: jsonStr,
        extension: 'json',
        mimeType: 'application/json',
      );
      if (!mounted) return;
      if (ok) _showToast('Backup JSON salvo!');
    } else if (action == 'import') {
      final res = await importJsonBackupPlatform();
      if (!mounted) return;
      if (res.ok && res.data != null) {
        widget.onImportBackup(res.data!);
        _showToast('Backup importado e mesclado!');
      } else if (res.error != null) {
        _showToast(res.error!);
      }
    }
  }

  Widget _buildHeader({
    required _DateRange range,
    required _StatsMetrics metrics,
    required List<FocusSession> filteredSessions,
    required List<_DistributionItem> distItems,
    required List<_BarBucket> bars,
    required String todayKey,
  }) {
    final leftGroup = Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text(
          'Estatísticas',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.15,
            color: Color.fromRGBO(250, 252, 255, 0.96),
          ),
        ),
        SegmentedGlass<StatsPeriod>(
          selected: _period,
          onSelected: (next) => setState(() {
            _period = next;
            _periodOffset = 0;
            _selectedBarKey = null;
            _selectedHeatmapKey = null;
          }),
          options: const [
            (StatsPeriod.today, 'Hoje'),
            (StatsPeriod.days7, '7 dias'),
            (StatsPeriod.days30, '30 dias'),
            (StatsPeriod.year1, '1 ano'),
          ],
        ),
      ],
    );

    final rightActions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_toastMsg != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: const Color.fromRGBO(124, 240, 194, 0.20),
              border: Border.all(
                color: const Color.fromRGBO(140, 246, 206, 0.42),
              ),
            ),
            child: Text(
              _toastMsg!,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Color(0xFFE6FFF5),
              ),
            ),
          ),
          const SizedBox(width: 7),
        ],
        _CircleIconBtn(
          icon: widget.syncing ? LucideIcons.refreshCw : LucideIcons.cloud,
          tooltip: widget.syncInfo.connected
              ? 'Sincronização GitHub Gist conectada'
              : 'Configurar sincronização GitHub Gist',
          selected: _syncOpen,
          connectedGlow: widget.syncInfo.connected,
          palette: widget.palette,
          onTap: () => setState(() => _syncOpen = !_syncOpen),
        ),
        const SizedBox(width: 7),
        PopupMenuButton<String>(
          tooltip: 'Exportar relatório ou backup',
          color: const Color(0xF0151C2E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color.fromRGBO(255, 255, 255, 0.18)),
          ),
          onSelected: (action) => _handleExportAction(
            action,
            range: range,
            metrics: metrics,
            filtered: filteredSessions,
            distItems: distItems,
            bars: bars,
            todayKey: todayKey,
          ),
          itemBuilder: (_) => const [
            PopupMenuItem<String>(
              value: 'csv',
              height: 36,
              child: _ExportMenuRow(
                icon: LucideIcons.fileSpreadsheet,
                label: 'Exportar CSV',
              ),
            ),
            PopupMenuItem<String>(
              value: 'md',
              height: 36,
              child: _ExportMenuRow(
                icon: LucideIcons.fileText,
                label: 'Relatório (.md)',
              ),
            ),
            PopupMenuDivider(height: 8),
            PopupMenuItem<String>(
              value: 'json',
              height: 36,
              child: _ExportMenuRow(
                icon: LucideIcons.fileCode,
                label: 'Backup JSON',
              ),
            ),
            PopupMenuItem<String>(
              value: 'import',
              height: 36,
              child: _ExportMenuRow(
                icon: LucideIcons.upload,
                label: 'Importar JSON',
              ),
            ),
          ],
          child: _CircleIconBtn(
            icon: LucideIcons.download,
            tooltip: 'Exportar relatório ou backup',
            selected: false,
            connectedGlow: false,
            palette: widget.palette,
            onTap: null,
          ),
        ),
        const SizedBox(width: 7),
        _CircleIconBtn(
          icon: LucideIcons.x,
          tooltip: 'Voltar ao relógio (Esc)',
          selected: false,
          connectedGlow: false,
          palette: widget.palette,
          onTap: widget.onClose,
        ),
      ],
    );

    final headerContent = Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 13, 18, 10),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Color.fromRGBO(255, 255, 255, 0.10)),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 500) {
            return Row(
              children: [
                leftGroup,
                Expanded(
                  child: widget.isDesktop
                      ? DragToMoveArea(
                          child: const SizedBox(height: 32),
                        )
                      : const SizedBox(height: 32),
                ),
                rightActions,
              ],
            );
          }
          return Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [leftGroup, rightActions],
          );
        },
      ),
    );

    return headerContent;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, now.hour);
    final todayKey = getDateKey(today);
    final range = _computeDateRange(today);

    final periodSessions = widget.sessions
        .where(
          (s) =>
              s.dateKey.compareTo(range.startKey) >= 0 &&
              s.dateKey.compareTo(range.endKey) <= 0,
        )
        .toList();
    final prevPeriodSessions = widget.sessions
        .where(
          (s) =>
              s.dateKey.compareTo(range.prevStartKey) >= 0 &&
              s.dateKey.compareTo(range.prevEndKey) <= 0,
        )
        .toList();

    final filteredSessions = _filterGroupId == 'all'
        ? periodSessions
        : periodSessions.where((s) => s.groupId == _filterGroupId).toList();
    final filteredPrevSessions = _filterGroupId == 'all'
        ? prevPeriodSessions
        : prevPeriodSessions.where((s) => s.groupId == _filterGroupId).toList();

    final metrics = _computeMetrics(
      filtered: filteredSessions,
      filteredPrev: filteredPrevSessions,
      today: today,
      todayKey: todayKey,
    );
    final bars = _computeActivityBars(
      range: range,
      filtered: filteredSessions,
      today: today,
      todayKey: todayKey,
    );
    final maxBarSec = bars.fold<int>(
      60,
      (prev, b) => math.max(prev, b.totalSeconds),
    );
    final distribution = _computeDistribution(periodSessions);
    final heatmap = _computeHeatmap(range: range, todayKey: todayKey);

    // Let LiquidGlassShell's tinted radial gradient & soft orbs shine through
    // cleanly (exact match to `.stats-overlay { background: var(--shell-bg); }`).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(
          range: range,
          metrics: metrics,
          filteredSessions: filteredSessions,
          distItems: distribution.items,
          bars: bars,
          todayKey: todayKey,
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 520;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_syncOpen) ...[
                      SyncSheet(
                        syncInfo: widget.syncInfo,
                        syncing: widget.syncing,
                        syncError: widget.syncError,
                        palette: widget.palette,
                        onConnect: widget.onConnectSync,
                        onSyncNow: widget.onSyncNow,
                        onToggleAutoSync: widget.onToggleAutoSync,
                        onDisconnect: widget.onDisconnectSync,
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Period Nav (left) + Group Actions (far right)
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _MiniCircleBtn(
                                icon: LucideIcons.chevronLeft,
                                tooltip: 'Período anterior',
                                onTap: () =>
                                    setState(() => _periodOffset -= 1),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                range.label,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: Color.fromRGBO(242, 246, 255, 0.92),
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              const SizedBox(width: 8),
                              _MiniCircleBtn(
                                icon: LucideIcons.chevronRight,
                                tooltip: 'Próximo período',
                                disabled: _periodOffset >= 0,
                                onTap: () => setState(
                                  () => _periodOffset = math.min(
                                    0,
                                    _periodOffset + 1,
                                  ),
                                ),
                              ),
                              if (_periodOffset < 0) ...[
                                const SizedBox(width: 8),
                                _GhostPillBtn(
                                  label: 'Atual',
                                  onTap: () =>
                                      setState(() => _periodOffset = 0),
                                ),
                              ],
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _GhostPillBtn(
                                icon: LucideIcons.plus,
                                label: 'Grupo',
                                active: _creatingGroup,
                                palette: widget.palette,
                                onTap: () => setState(() {
                                  _creatingGroup = !_creatingGroup;
                                  _managingGroups = false;
                                }),
                              ),
                              const SizedBox(width: 6),
                              _GhostPillBtn(
                                icon: LucideIcons.slidersHorizontal,
                                tooltip: 'Gerenciar grupos',
                                active: _managingGroups,
                                palette: widget.palette,
                                onTap: () => setState(() {
                                  _managingGroups = !_managingGroups;
                                  _creatingGroup = false;
                                }),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 11),

                    // Group Filter Chips
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _GroupFilterChip(
                          label: 'Todos',
                          active: _filterGroupId == 'all',
                          palette: widget.palette,
                          onTap: () => setState(() => _filterGroupId = 'all'),
                        ),
                        for (final g in widget.groups)
                          _GroupFilterChip(
                            label: g.name,
                            color: Color(g.colorHex),
                            active: _filterGroupId == g.id,
                            isCurrentClockGroup: widget.activeGroupId == g.id,
                            palette: widget.palette,
                            onTap: () => setState(() {
                              _filterGroupId =
                                  _filterGroupId == g.id ? 'all' : g.id;
                            }),
                          ),
                      ],
                    ),

                    // Inline New Group Creator
                    if (_creatingGroup) ...[
                      const SizedBox(height: 10),
                      _buildNewGroupCard(),
                    ],

                    // Inline Group Manager
                    if (_managingGroups) ...[
                      const SizedBox(height: 10),
                      _buildGroupManagerCard(),
                    ],

                    const SizedBox(height: 12),

                    // 4 Rhythm KPIs
                    _buildKpiGrid(metrics, wide: wide),

                    const SizedBox(height: 10),

                    // Personal Records Strip (4 equal-width cards)
                    _buildRecordsStrip(metrics, wide: wide),

                    const SizedBox(height: 12),

                    // Main Visualizations: Equal 50/50 Stacked Activity Bars + Donut
                    if (wide)
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: _buildActivityCard(bars, maxBarSec)),
                            const SizedBox(width: 10),
                            Expanded(child: _buildDonutCard(distribution)),
                          ],
                        ),
                      )
                    else ...[
                      _buildActivityCard(bars, maxBarSec),
                      const SizedBox(height: 10),
                      _buildDonutCard(distribution),
                    ],

                    const SizedBox(height: 10),

                    // Bottom Row: Equal 50/50 Consistency Heatmap + Recent Sessions
                    if (wide && _period != StatsPeriod.year1)
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: _buildHeatmapCard(heatmap)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildSessionsCard(
                                filteredSessions,
                                todayKey,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      _buildHeatmapCard(heatmap),
                      const SizedBox(height: 10),
                      _buildSessionsCard(filteredSessions, todayKey),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNewGroupCard() {
    return _GlassStatsCard(
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _newGroupCtrl,
                  autofocus: true,
                  maxLength: 32,
                  onSubmitted: (_) => _handleCreateGroup(),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color.fromRGBO(246, 250, 255, 0.95),
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Nome do grupo (ex: Faculdade, Projeto X)...',
                    hintStyle: const TextStyle(
                      fontSize: 11.5,
                      color: Color.fromRGBO(210, 224, 248, 0.45),
                    ),
                    isDense: true,
                    filled: true,
                    fillColor: const Color.fromRGBO(8, 12, 22, 0.45),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: Color.fromRGBO(255, 255, 255, 0.14),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: widget.palette.accentBorder),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _GhostPillBtn(
                icon: LucideIcons.check,
                label: 'Criar',
                active: true,
                palette: widget.palette,
                onTap: _handleCreateGroup,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final hex in groupColorPalette)
                GestureDetector(
                  onTap: () => setState(() => _newGroupColor = hex),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(hex),
                        border: Border.all(
                          color: _newGroupColor == hex
                              ? Colors.white
                              : Colors.transparent,
                          width: 2,
                        ),
                        boxShadow: _newGroupColor == hex
                            ? const [
                                BoxShadow(
                                  color: Color.fromRGBO(255, 255, 255, 0.55),
                                  blurRadius: 10,
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGroupManagerCard() {
    return _GlassStatsCard(
      radius: 16,
      child: Column(
        children: [
          for (var i = 0; i < widget.groups.length; i++) ...[
            if (i > 0) const SizedBox(height: 7),
            _buildGroupManageRow(widget.groups[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildGroupManageRow(FocusGroup g) {
    final isEditing = _editingGroupId == g.id;
    final isCurrent = widget.activeGroupId == g.id;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: const Color.fromRGBO(0, 0, 0, 0.18),
        border: Border.all(color: const Color.fromRGBO(255, 255, 255, 0.08)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(g.colorHex),
                ),
              ),
              const SizedBox(width: 8),
              if (isEditing)
                SizedBox(
                  width: 145,
                  child: TextField(
                    controller: _editGroupCtrl,
                    autofocus: true,
                    maxLength: 32,
                    onSubmitted: (_) => _saveEditGroup(g.id),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color.fromRGBO(246, 250, 255, 0.95),
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      isDense: true,
                      filled: true,
                      fillColor: const Color.fromRGBO(8, 12, 22, 0.5),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: widget.palette.accentBorder,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: widget.palette.accentStart,
                        ),
                      ),
                    ),
                  ),
                )
              else
                Text(
                  g.name,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: Color.fromRGBO(242, 247, 255, 0.92),
                  ),
                ),
            ],
          ),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final hex in groupColorPalette)
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => widget.onUpdateGroup(g.id, colorHex: hex),
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(hex),
                        border: Border.all(
                          color: g.colorHex == hex
                              ? Colors.white
                              : Colors.transparent,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              if (!isCurrent)
                _GhostPillBtn(
                  label: 'Usar',
                  onTap: () => widget.onSelectActiveGroup(g.id),
                ),
              _MiniIconAction(
                icon: isEditing ? LucideIcons.check : LucideIcons.pencil,
                tooltip: isEditing ? 'Salvar' : 'Renomear',
                color: isEditing
                    ? const Color(0xFF4EE0A6)
                    : const Color.fromRGBO(220, 232, 255, 0.72),
                onTap: () {
                  if (isEditing) {
                    _saveEditGroup(g.id);
                  } else {
                    setState(() {
                      _editingGroupId = g.id;
                      _editGroupCtrl.text = g.name;
                    });
                  }
                },
              ),
              if (widget.groups.length > 1)
                _MiniIconAction(
                  icon: LucideIcons.trash2,
                  tooltip: 'Excluir grupo',
                  color: const Color(0xFFF47CA0),
                  onTap: () {
                    if (_filterGroupId == g.id) {
                      setState(() => _filterGroupId = 'all');
                    }
                    widget.onDeleteGroup(g.id);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKpiGrid(_StatsMetrics m, {required bool wide}) {
    final cards = [
      _KpiCard(
        label: 'Total',
        value: formatDurationShort(m.totalSeconds),
        deltaPct: m.deltaPct,
      ),
      _KpiCard(
        label: 'Média / dia',
        value: formatDurationShort(m.avgDailySeconds),
      ),
      _KpiCard(label: 'Sequência', value: '${m.streakDays}d'),
      _KpiCard(label: 'Melhor turno', value: m.bestShift, isTextValue: true),
    ];

    if (wide) {
      return Row(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: cards[i]),
          ],
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 8),
            Expanded(child: cards[1]),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: cards[2]),
            const SizedBox(width: 8),
            Expanded(child: cards[3]),
          ],
        ),
      ],
    );
  }

  Widget _buildRecordsStrip(_StatsMetrics m, {required bool wide}) {
    final pills = [
      _RecordPill(label: 'Melhor dia', value: m.bestDayLabel),
      _RecordPill(label: 'Dia mais produtivo', value: m.bestWeekdayLabel),
      _RecordPill(label: 'Recorde sequência', value: '${m.longestStreak}d'),
      _RecordPill(label: 'Mês recorde', value: m.bestMonthLabel),
    ];

    if (wide) {
      return Row(
        children: [
          for (var i = 0; i < pills.length; i++) ...[
            if (i > 0) const SizedBox(width: 7),
            Expanded(child: pills[i]),
          ],
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: pills[0]),
            const SizedBox(width: 7),
            Expanded(child: pills[1]),
          ],
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            Expanded(child: pills[2]),
            const SizedBox(width: 7),
            Expanded(child: pills[3]),
          ],
        ),
      ],
    );
  }

  Widget _buildActivityCard(List<_BarBucket> bars, int maxBarSec) {
    final dense = _period == StatsPeriod.days30;
    final selectedBar = _selectedBarKey == null
        ? null
        : bars.where((b) => b.key == _selectedBarKey).firstOrNull;

    return _GlassStatsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _period == StatsPeriod.year1
                    ? 'Atividade · 12 meses'
                    : 'Atividade',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color.fromRGBO(240, 246, 255, 0.88),
                ),
              ),
              if (selectedBar != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: const Color.fromRGBO(255, 255, 255, 0.10),
                        border: Border.all(
                          color: widget.palette.accentBorder,
                        ),
                      ),
                      child: Text(
                        '${selectedBar.tooltipTitle} · ${formatDurationShort(selectedBar.totalSeconds)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: Color.fromRGBO(246, 250, 255, 0.94),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 118,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < bars.length; i++) ...[
                  if (i > 0) SizedBox(width: dense ? 2 : 6),
                  Expanded(
                    child: _StackedBarColumn(
                      bucket: bars[i],
                      maxSeconds: maxBarSec,
                      dense: dense,
                      selected: _selectedBarKey == bars[i].key,
                      accentBorder: widget.palette.accentBorder,
                      onTap: () => setState(() {
                        _selectedBarKey = _selectedBarKey == bars[i].key
                            ? null
                            : bars[i].key;
                      }),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDonutCard(
    ({int total, List<_DistributionItem> items}) distribution,
  ) {
    return _GlassStatsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Por grupo',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color.fromRGBO(240, 246, 255, 0.88),
            ),
          ),
          const SizedBox(height: 12),
          if (distribution.total == 0)
            const SizedBox(
              height: 118,
              child: Center(
                child: Text(
                  'Sem registros neste período.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Color.fromRGBO(214, 226, 248, 0.56),
                  ),
                ),
              ),
            )
          else
            SizedBox(
              height: 118,
              child: Row(
                children: [
                  SizedBox(
                    width: 102,
                    height: 102,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: const Size(102, 102),
                          painter: _DonutChartPainter(
                            total: distribution.total,
                            items: distribution.items,
                          ),
                        ),
                        Text(
                          formatDurationShort(distribution.total),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                            color: Color.fromRGBO(250, 252, 255, 0.96),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          for (final item in distribution.items)
                            MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                onTap: () => setState(() {
                                  _filterGroupId =
                                      _filterGroupId == item.groupId
                                      ? 'all'
                                      : item.groupId;
                                }),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 4),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(9),
                                    color: _filterGroupId == item.groupId
                                        ? const Color.fromRGBO(
                                            255,
                                            255,
                                            255,
                                            0.14,
                                          )
                                        : Colors.transparent,
                                    border: Border.all(
                                      color: _filterGroupId == item.groupId
                                          ? const Color.fromRGBO(
                                              255,
                                              255,
                                              255,
                                              0.20,
                                            )
                                          : Colors.transparent,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Color(item.colorHex),
                                        ),
                                      ),
                                      const SizedBox(width: 7),
                                      Expanded(
                                        child: Text(
                                          item.name,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: Color.fromRGBO(
                                              235,
                                              242,
                                              255,
                                              0.88,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${formatDurationShort(item.seconds)} · ${item.pct}%',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                          color: Color.fromRGBO(
                                            214,
                                            226,
                                            248,
                                            0.72,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  BoxDecoration _heatmapDecoration(_HeatmapCell cell, {double? size}) {
    final accent = widget.palette.accentStart;
    final radius = BorderRadius.circular(size != null ? 3 : 6);

    Color? color;
    Gradient? gradient;
    Color borderColor = const Color.fromRGBO(255, 255, 255, 0.08);
    List<BoxShadow>? shadow;

    switch (cell.level) {
      case 1:
        color = accent.withValues(alpha: 0.26);
        borderColor = accent.withValues(alpha: 0.38);
      case 2:
        color = accent.withValues(alpha: 0.48);
        borderColor = accent.withValues(alpha: 0.60);
      case 3:
        color = accent.withValues(alpha: 0.72);
        borderColor = widget.palette.accentEnd.withValues(alpha: 0.75);
      case 4:
        gradient = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent, widget.palette.accentEnd],
        );
        borderColor = const Color.fromRGBO(255, 255, 255, 0.55);
        shadow = [
          BoxShadow(color: widget.palette.accentGlow, blurRadius: 10),
        ];
      default:
        color = const Color.fromRGBO(255, 255, 255, 0.06);
    }

    return BoxDecoration(
      borderRadius: radius,
      color: color,
      gradient: gradient,
      border: Border.all(
        color: cell.isToday
            ? const Color.fromRGBO(255, 255, 255, 0.72)
            : borderColor,
        width: cell.isToday ? 1.5 : 1.0,
      ),
      boxShadow: shadow,
    );
  }

  Widget _buildHeatmapCard(List<_HeatmapCell> cells) {
    final isAnnual = _period == StatsPeriod.year1;
    final selectedCell = _selectedHeatmapKey == null
        ? null
        : cells.where((c) => c.key == _selectedHeatmapKey).firstOrNull;

    return _GlassStatsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                isAnnual ? 'Constância · 52 semanas' : 'Constância · 30 dias',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color.fromRGBO(240, 246, 255, 0.88),
                ),
              ),
              if (selectedCell != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: const Color.fromRGBO(255, 255, 255, 0.10),
                        border: Border.all(
                          color: widget.palette.accentBorder,
                        ),
                      ),
                      child: Text(
                        '${selectedCell.label} · ${formatDurationShort(selectedCell.seconds)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: Color.fromRGBO(246, 250, 255, 0.94),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (isAnnual)
            Center(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var week = 0; week < 52; week++) ...[
                      if (week > 0) const SizedBox(width: 3),
                      Column(
                        children: [
                          for (var day = 0; day < 7; day++) ...[
                            if (day > 0) const SizedBox(height: 3),
                            if (week * 7 + day < cells.length)
                              _buildHeatmapTile(
                                cells[week * 7 + day],
                                size: 11,
                              ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            )
          else
            Column(
              children: [
                for (var row = 0; row < 3; row++) ...[
                  if (row > 0) const SizedBox(height: 5),
                  Row(
                    children: [
                      for (var col = 0; col < 10; col++) ...[
                        if (col > 0) const SizedBox(width: 5),
                        Expanded(
                          child: AspectRatio(
                            aspectRatio: 1.0,
                            child: row * 10 + col < cells.length
                                ? _buildHeatmapTile(cells[row * 10 + col])
                                : const SizedBox.shrink(),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildHeatmapTile(_HeatmapCell cell, {double? size}) {
    final selected = _selectedHeatmapKey == cell.key;
    final deco = _heatmapDecoration(cell, size: size);
    return Tooltip(
      message: '${cell.label}: ${formatDurationShort(cell.seconds)}',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => setState(() {
            _selectedHeatmapKey = selected ? null : cell.key;
          }),
          child: Container(
            width: size,
            height: size,
            decoration: selected
                ? deco.copyWith(
                    border: Border.all(color: Colors.white, width: 1.6),
                  )
                : deco,
          ),
        ),
      ),
    );
  }

  Widget _buildSessionsCard(List<FocusSession> filtered, String todayKey) {
    final visible = filtered.take(18).toList();
    return _GlassStatsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Sessões recentes',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color.fromRGBO(240, 246, 255, 0.88),
            ),
          ),
          const SizedBox(height: 10),
          if (visible.isEmpty)
            const SizedBox(
              height: 110,
              child: Center(
                child: Text(
                  'Sem sessões registradas neste período.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Color.fromRGBO(214, 226, 248, 0.56),
                  ),
                ),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 158),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (var i = 0; i < visible.length; i++) ...[
                      if (i > 0) const SizedBox(height: 5),
                      _buildSessionRow(visible[i], todayKey),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSessionRow(FocusSession sess, String todayKey) {
    final g = _resolveGroup(sess.groupId);
    final isLive = sess.id == 'live-draft';
    final isEditing = _editingSessionId == sess.id;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: const Color.fromRGBO(0, 0, 0, 0.16),
        border: Border.all(color: const Color.fromRGBO(255, 255, 255, 0.07)),
      ),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Color(g.colorHex),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  g.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: Color.fromRGBO(246, 249, 255, 0.92),
                  ),
                ),
                if (isEditing)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: TextField(
                      controller: _editSessionNoteCtrl,
                      autofocus: true,
                      maxLength: 80,
                      onSubmitted: (val) {
                        widget.onUpdateSessionNote(sess.id, val);
                        setState(() => _editingSessionId = null);
                      },
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color.fromRGBO(242, 247, 255, 0.92),
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: 'Nota da sessão...',
                        hintStyle: const TextStyle(
                          fontSize: 11,
                          color: Color.fromRGBO(208, 222, 248, 0.45),
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: const Color.fromRGBO(8, 12, 22, 0.5),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(7),
                          borderSide: BorderSide(
                            color: widget.palette.accentBorder,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(7),
                          borderSide: BorderSide(
                            color: widget.palette.accentStart,
                          ),
                        ),
                      ),
                    ),
                  )
                else if (sess.note != null && sess.note!.isNotEmpty)
                  GestureDetector(
                    onTap: isLive
                        ? null
                        : () => setState(() {
                            _editingSessionId = sess.id;
                            _editSessionNoteCtrl.text = sess.note ?? '';
                          }),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 1.5),
                      child: Text(
                        sess.note!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: Color.fromRGBO(214, 226, 248, 0.60),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            isLive
                ? 'Em andamento'
                : _formatSessionTime(sess.startedAt, todayKey),
            style: TextStyle(
              fontSize: 10.5,
              color: isLive
                  ? const Color(0xFF4EE0A6)
                  : const Color.fromRGBO(214, 226, 248, 0.58),
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 36),
            child: Text(
              formatDurationShort(sess.durationSeconds),
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
                color: Color.fromRGBO(242, 246, 255, 0.90),
              ),
            ),
          ),
          if (!isLive) ...[
            const SizedBox(width: 4),
            _MiniIconAction(
              icon: isEditing ? LucideIcons.check : LucideIcons.pencil,
              tooltip: isEditing
                  ? 'Salvar nota'
                  : (sess.note != null ? 'Editar nota' : 'Adicionar nota'),
              color: isEditing
                  ? const Color(0xFF4EE0A6)
                  : const Color.fromRGBO(235, 242, 255, 0.45),
              onTap: () {
                if (isEditing) {
                  widget.onUpdateSessionNote(
                    sess.id,
                    _editSessionNoteCtrl.text,
                  );
                  setState(() => _editingSessionId = null);
                } else {
                  setState(() {
                    _editingSessionId = sess.id;
                    _editSessionNoteCtrl.text = sess.note ?? '';
                  });
                }
              },
            ),
            _MiniIconAction(
              icon: LucideIcons.trash2,
              tooltip: 'Excluir sessão',
              color: const Color.fromRGBO(235, 242, 255, 0.45),
              onTap: () => widget.onDeleteSession(sess.id),
            ),
          ],
        ],
      ),
    );
  }
}

class _DateRange {
  const _DateRange({
    required this.startDate,
    required this.endDate,
    required this.startKey,
    required this.endKey,
    required this.prevStartKey,
    required this.prevEndKey,
    required this.label,
  });

  final DateTime startDate;
  final DateTime endDate;
  final String startKey;
  final String endKey;
  final String prevStartKey;
  final String prevEndKey;
  final String label;
}

class _StatsMetrics {
  const _StatsMetrics({
    required this.totalSeconds,
    required this.deltaPct,
    required this.avgDailySeconds,
    required this.streakDays,
    required this.longestStreak,
    required this.bestDayLabel,
    required this.bestMonthLabel,
    required this.bestWeekdayLabel,
    required this.bestShift,
  });

  final int totalSeconds;
  final int? deltaPct;
  final int avgDailySeconds;
  final int streakDays;
  final int longestStreak;
  final String bestDayLabel;
  final String bestMonthLabel;
  final String bestWeekdayLabel;
  final String bestShift;
}

class _BarSegment {
  const _BarSegment({
    required this.groupId,
    required this.colorHex,
    required this.name,
    required this.seconds,
  });

  final String groupId;
  final int colorHex;
  final String name;
  final int seconds;
}

class _BarBucket {
  const _BarBucket({
    required this.key,
    required this.label,
    required this.tooltipTitle,
    required this.totalSeconds,
    required this.isHighlight,
    required this.segments,
  });

  final String key;
  final String label;
  final String tooltipTitle;
  final int totalSeconds;
  final bool isHighlight;
  final List<_BarSegment> segments;
}

class _DistributionItem {
  const _DistributionItem({
    required this.groupId,
    required this.name,
    required this.colorHex,
    required this.seconds,
    required this.pct,
  });

  final String groupId;
  final String name;
  final int colorHex;
  final int seconds;
  final int pct;
}

class _HeatmapCell {
  const _HeatmapCell({
    required this.key,
    required this.label,
    required this.seconds,
    required this.isToday,
    required this.level,
  });

  final String key;
  final String label;
  final int seconds;
  final bool isToday;
  final int level;
}

class _GlassStatsCard extends StatelessWidget {
  const _GlassStatsCard({required this.child, this.radius = 18});

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.fromRGBO(255, 255, 255, 0.075),
            Color.fromRGBO(255, 255, 255, 0.025),
          ],
        ),
        border: Border.all(color: const Color.fromRGBO(255, 255, 255, 0.14)),
      ),
      child: child,
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    this.deltaPct,
    this.isTextValue = false,
  });

  final String label;
  final String value;
  final int? deltaPct;
  final bool isTextValue;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.fromRGBO(255, 255, 255, 0.09),
            Color.fromRGBO(255, 255, 255, 0.03),
          ],
        ),
        border: Border.all(color: const Color.fromRGBO(255, 255, 255, 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Color.fromRGBO(214, 226, 248, 0.68),
                  ),
                ),
              ),
              if (deltaPct != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: deltaPct! >= 0
                        ? const Color.fromRGBO(78, 224, 166, 0.18)
                        : const Color.fromRGBO(255, 134, 146, 0.18),
                  ),
                  child: Text(
                    '${deltaPct! >= 0 ? '+' : ''}$deltaPct%',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: deltaPct! >= 0
                          ? const Color(0xFF7CF0BE)
                          : const Color(0xFFFFA8B2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: isTextValue ? 16 : 19,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.35,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: const Color.fromRGBO(250, 252, 255, 0.96),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordPill extends StatelessWidget {
  const _RecordPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: const Color.fromRGBO(0, 0, 0, 0.18),
        border: Border.all(color: const Color.fromRGBO(255, 255, 255, 0.10)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                color: Color.fromRGBO(214, 226, 248, 0.62),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
              color: Color.fromRGBO(248, 250, 255, 0.94),
            ),
          ),
        ],
      ),
    );
  }
}

class _StackedBarColumn extends StatelessWidget {
  const _StackedBarColumn({
    required this.bucket,
    required this.maxSeconds,
    required this.dense,
    required this.selected,
    required this.accentBorder,
    required this.onTap,
  });

  final _BarBucket bucket;
  final int maxSeconds;
  final bool dense;
  final bool selected;
  final Color accentBorder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ratio = bucket.totalSeconds > 0
        ? (bucket.totalSeconds / maxSeconds).clamp(0.08, 1.0)
        : 0.0;
    final details = bucket.segments
        .map((s) => '${s.name}: ${formatDurationShort(s.seconds)}')
        .join(' · ');
    final tip = bucket.totalSeconds > 0
        ? '${bucket.tooltipTitle} — ${formatDurationShort(bucket.totalSeconds)} ($details)'
        : '${bucket.tooltipTitle} — 0m';

    final radius = BorderRadius.circular(dense ? 4 : 999);

    return Tooltip(
      message: tip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: dense ? 9 : 16),
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(dense ? 0 : 1),
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        color: selected
                            ? const Color.fromRGBO(255, 255, 255, 0.14)
                            : const Color.fromRGBO(255, 255, 255, 0.06),
                        border: selected
                            ? Border.all(color: accentBorder, width: 1.2)
                            : (dense
                                  ? null
                                  : Border.all(
                                      color: const Color.fromRGBO(
                                        255,
                                        255,
                                        255,
                                        0.08,
                                      ),
                                    )),
                      ),
                      alignment: Alignment.bottomCenter,
                      child: ratio > 0
                          ? FractionallySizedBox(
                              heightFactor: ratio,
                              widthFactor: 1.0,
                              child: ClipRRect(
                                borderRadius: radius,
                                child: Column(
                                  children: [
                                    for (
                                      var i = 0;
                                      i < bucket.segments.length;
                                      i++
                                    )
                                      Expanded(
                                        flex: math.max(
                                          1,
                                          bucket.segments[i].seconds,
                                        ),
                                        child: Container(
                                          margin: EdgeInsets.only(
                                            top: i > 0 ? 1 : 0,
                                          ),
                                          color: Color(
                                            bucket.segments[i].colorHex,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 13,
                child: Text(
                  bucket.label,
                  overflow: TextOverflow.visible,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: (bucket.isHighlight || selected)
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: (bucket.isHighlight || selected)
                        ? const Color.fromRGBO(250, 252, 255, 0.96)
                        : const Color.fromRGBO(214, 226, 248, 0.58),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  const _DonutChartPainter({required this.total, required this.items});

  final int total;
  final List<_DistributionItem> items;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 8;
    const strokeWidth = 10.0;

    final bgPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = const Color.fromRGBO(255, 255, 255, 0.08);
    canvas.drawCircle(center, radius, bgPaint);

    if (total <= 0) return;

    var startAngle = -math.pi / 2;
    const gapAngle = 0.05;
    final rect = Rect.fromCircle(center: center, radius: radius);

    for (final item in items) {
      final sweep = (item.seconds / total) * math.pi * 2;
      final drawSweep = items.length > 1
          ? math.max(0.04, sweep - gapAngle)
          : sweep;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = Color(item.colorHex);
      canvas.drawArc(rect, startAngle, drawSweep, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) =>
      oldDelegate.total != total || oldDelegate.items != items;
}

class _CircleIconBtn extends StatelessWidget {
  const _CircleIconBtn({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.connectedGlow,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool selected;
  final bool connectedGlow;
  final GlassPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final button = Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.fromRGBO(255, 255, 255, 0.14),
            Color.fromRGBO(255, 255, 255, 0.05),
          ],
        ),
        border: Border.all(
          color: selected
              ? palette.accentBorder
              : connectedGlow
              ? const Color.fromRGBO(78, 224, 166, 0.50)
              : const Color.fromRGBO(255, 255, 255, 0.18),
        ),
        boxShadow: connectedGlow
            ? [
                BoxShadow(
                  color: const Color(0xFF4EE0A6).withValues(alpha: 0.35),
                  blurRadius: 12,
                ),
              ]
            : selected
            ? [BoxShadow(color: palette.accentGlow, blurRadius: 12)]
            : null,
      ),
      child: Icon(
        icon,
        size: 14.5,
        color: connectedGlow && !selected
            ? const Color(0xFF90F5CA)
            : const Color.fromRGBO(244, 248, 255, 0.92),
      ),
    );

    if (onTap == null) return button;
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(onTap: onTap, child: button),
      ),
    );
  }
}

class _MiniCircleBtn extends StatelessWidget {
  const _MiniCircleBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.disabled = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: disabled ? 0.35 : 1.0,
        child: MouseRegion(
          cursor: disabled
              ? SystemMouseCursors.basic
              : SystemMouseCursors.click,
          child: GestureDetector(
            onTap: disabled ? null : onTap,
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.fromRGBO(255, 255, 255, 0.12),
                    Color.fromRGBO(255, 255, 255, 0.04),
                  ],
                ),
                border: Border.all(
                  color: const Color.fromRGBO(255, 255, 255, 0.16),
                ),
              ),
              child: Icon(
                icon,
                size: 13,
                color: const Color.fromRGBO(240, 246, 255, 0.90),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GhostPillBtn extends StatelessWidget {
  const _GhostPillBtn({
    this.icon,
    this.label,
    this.tooltip,
    this.active = false,
    this.palette,
    required this.onTap,
  });

  final IconData? icon;
  final String? label;
  final String? tooltip;
  final bool active;
  final GlassPalette? palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final child = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: label != null ? 11 : 9,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: active && palette != null
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.fromRGBO(255, 255, 255, 0.24),
                      Color.fromRGBO(255, 255, 255, 0.12),
                    ],
                  )
                : const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.fromRGBO(255, 255, 255, 0.11),
                      Color.fromRGBO(255, 255, 255, 0.04),
                    ],
                  ),
            border: Border.all(
              color: active && palette != null
                  ? palette!.accentBorder
                  : const Color.fromRGBO(255, 255, 255, 0.16),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null)
                Icon(
                  icon,
                  size: 12.5,
                  color: const Color.fromRGBO(242, 247, 255, 0.90),
                ),
              if (icon != null && label != null) const SizedBox(width: 5),
              if (label != null)
                Text(
                  label!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: Color.fromRGBO(242, 247, 255, 0.90),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (tooltip != null) return Tooltip(message: tooltip!, child: child);
    return child;
  }
}

class _GroupFilterChip extends StatelessWidget {
  const _GroupFilterChip({
    required this.label,
    required this.active,
    required this.palette,
    required this.onTap,
    this.color,
    this.isCurrentClockGroup = false,
  });

  final String label;
  final bool active;
  final GlassPalette palette;
  final VoidCallback onTap;
  final Color? color;
  final bool isCurrentClockGroup;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: active
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.fromRGBO(255, 255, 255, 0.24),
                      Color.fromRGBO(255, 255, 255, 0.10),
                    ],
                  )
                : const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.fromRGBO(255, 255, 255, 0.09),
                      Color.fromRGBO(255, 255, 255, 0.03),
                    ],
                  ),
            border: Border.all(
              color: active
                  ? palette.accentBorder
                  : const Color.fromRGBO(255, 255, 255, 0.14),
            ),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: palette.accentGlow,
                      blurRadius: 12,
                      spreadRadius: -2,
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (color != null) ...[
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: active
                      ? Colors.white
                      : const Color.fromRGBO(235, 242, 255, 0.86),
                ),
              ),
              if (isCurrentClockGroup) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: const Color.fromRGBO(255, 255, 255, 0.16),
                  ),
                  child: const Text(
                    'ativo',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w500,
                      color: Color.fromRGBO(248, 250, 255, 0.92),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniIconAction extends StatelessWidget {
  const _MiniIconAction({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(icon, size: 12, color: color),
          ),
        ),
      ),
    );
  }
}

class _ExportMenuRow extends StatelessWidget {
  const _ExportMenuRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 13.5, color: const Color.fromRGBO(220, 232, 255, 0.85)),
        const SizedBox(width: 9),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Color.fromRGBO(242, 247, 255, 0.92),
          ),
        ),
      ],
    );
  }
}
