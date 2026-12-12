import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../audio/flip_audio_service.dart';
import '../models/flipclock_models.dart';
import '../platform/android_foreground_service.dart';
import '../platform/gist_sync_service.dart';
import '../platform/notification_service.dart';

bool get _isRunningInTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

/// Wall-clock-anchored timer engine matching FlipClock v2.1.0 behavior.
///
/// Updates every 1s while the window is active (so the Liquid Glass progress
/// filament advances smoothly even when seconds digits are hidden), and drops
/// to 1 wakeup per minute when unfocused/occluded with seconds hidden.
class FlipClockEngine extends ChangeNotifier {
  FlipClockEngine({
    FlipAudioBackend? audio,
    FlipNotificationBackend? notifications,
    AndroidForegroundBridge? foreground,
    GistSyncBackend? gistSync,
  }) : _audio =
           audio ??
           (_isRunningInTest
               ? const NoopFlipAudioBackend()
               : FlipAudioService()),
       _notifications =
           notifications ??
           (_isRunningInTest
               ? const NoopFlipNotificationBackend()
               : FlipNotificationService()),
       _foreground =
           foreground ??
           (_isRunningInTest
               ? const NoopAndroidForegroundBridge()
               : AndroidForegroundServiceClient()),
       _gistSync =
           gistSync ??
           (_isRunningInTest
               ? const NoopGistSyncBackend()
               : GistSyncService()) {
    _displaySeconds = _phaseDurationSeconds(activePreset, _phase);
    _foreground.setActionHandler(_handleForegroundAction);
    _restoreState();
  }

  static const int minCommitSeconds = 5;
  static const _prefStateKey = 'flipclock_liquid_state_v2';
  static const _prefPerfKey = 'flipclock_perf_mode_v1';

  final FlipAudioBackend _audio;
  final FlipNotificationBackend _notifications;
  final AndroidForegroundBridge _foreground;
  final GistSyncBackend _gistSync;
  final math.Random _rng = math.Random();

  List<PresetConfig> _presets = List<PresetConfig>.from(builtInPresets);
  List<FocusGroup> _groups = List<FocusGroup>.from(defaultGroups);
  List<FocusSession> _sessions = [];
  List<String> _deletedSessionIds = [];
  List<String> _deletedGroupIds = [];
  List<String> _deletedPresetIds = [];
  int _updatedAt = DateTime.now().millisecondsSinceEpoch;
  bool _disposed = false;

  String _activePresetId = builtInPresets.first.id;
  int _customTimerMinutes = 10;
  String _activeGroupId = defaultGroups.first.id;
  String _sessionNote = '';
  AppSettings _settings = const AppSettings();
  PerformanceMode _performanceMode = PerformanceMode.balanced;

  PomodoroPhase _phase = PomodoroPhase.focus;
  int _cycleCount = 1;
  bool _isRunning = false;
  bool _isWindowIdle = false;
  int _displaySeconds = 25 * 60;

  ActiveSessionDraft? _activeSessionDraft;
  String? _completionPrompt;

  SyncStatusInfo _syncInfo = const SyncStatusInfo();
  bool _syncing = false;
  String? _syncError;
  bool _syncInFlight = false;
  Timer? _autoSyncTimer;

  int? _targetEndMs;
  int? _stopwatchOriginMs;
  Timer? _tickTimer;

  List<PresetConfig> get presets => List.unmodifiable(_presets);
  List<FocusGroup> get groups => List.unmodifiable(_groups);
  List<FocusSession> get sessions => List.unmodifiable(_sessions);

  /// Combined sessions list including the live in-progress draft when running.
  List<FocusSession> get liveSessions {
    final draft = _activeSessionDraft;
    if (draft == null || draft.elapsedSeconds < 1) {
      return List.unmodifiable(_sessions);
    }
    final cleanNote = _sessionNote.trim().isNotEmpty
        ? _sessionNote.trim()
        : draft.note;
    final liveEntry = FocusSession(
      id: 'live-draft',
      groupId: draft.groupId,
      mode: draft.mode,
      startedAt: draft.startedAt,
      endedAt: DateTime.now().millisecondsSinceEpoch,
      durationSeconds: draft.elapsedSeconds,
      dateKey: getDateKey(DateTime.fromMillisecondsSinceEpoch(draft.startedAt)),
      completedCycle: false,
      note: cleanNote,
    );
    return List.unmodifiable([liveEntry, ..._sessions]);
  }

  List<String> get deletedSessionIds => List.unmodifiable(_deletedSessionIds);
  List<String> get deletedGroupIds => List.unmodifiable(_deletedGroupIds);
  List<String> get deletedPresetIds => List.unmodifiable(_deletedPresetIds);
  int get updatedAt => _updatedAt;

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  SyncStatusInfo get syncInfo => _syncInfo;
  bool get syncing => _syncing;
  String? get syncError => _syncError;

  PresetConfig get activePreset => _presets.firstWhere(
    (p) => p.id == _activePresetId,
    orElse: () => _presets.first,
  );

  FocusGroup get activeGroup => _groups.firstWhere(
    (g) => g.id == _activeGroupId,
    orElse: () => _groups.first,
  );

  int get customTimerMinutes => _customTimerMinutes;
  String get sessionNote => _sessionNote;
  String? get completionPrompt => _completionPrompt;
  AppSettings get settings => _settings;
  PerformanceMode get performanceMode => _performanceMode;

  PomodoroPhase get phase => _phase;
  int get cycleCount => _cycleCount;
  bool get isRunning => _isRunning;
  int get displaySeconds => _displaySeconds;
  bool get isCountdown => activePreset.mode != TimerMode.stopwatch;

  GlassTint get glassTint => _settings.glassTint;
  bool get showSeconds => _settings.showSeconds;

  bool get isAmbientActive {
    if (_settings.ambientPreset == AmbientPreset.off) return false;
    if (!_settings.ambientOnlyWhileFocus) return true;
    final inFocus =
        activePreset.mode != TimerMode.pomodoro || _phase == PomodoroPhase.focus;
    return _isRunning && inFocus;
  }

  String _phaseLabelFor(TimerMode mode, PomodoroPhase p) {
    switch (mode) {
      case TimerMode.stopwatch:
        return 'Cronômetro';
      case TimerMode.timer:
        return 'Timer';
      case TimerMode.pomodoro:
        switch (p) {
          case PomodoroPhase.shortBreak:
            return 'Pausa Curta';
          case PomodoroPhase.longBreak:
            return 'Pausa Longa';
          case PomodoroPhase.focus:
            return 'Foco';
        }
    }
  }

  String get phaseLabel => _phaseLabelFor(activePreset.mode, _phase);

  String get statusText {
    if (activePreset.mode == TimerMode.pomodoro) {
      return '${activePreset.name} · $phaseLabel $_cycleCount/${activePreset.cyclesBeforeLongBreak}';
    }
    return activePreset.name;
  }

  String _ambientLabel(AmbientPreset preset) {
    switch (preset) {
      case AmbientPreset.off:
        return 'Off';
      case AmbientPreset.brown:
        return 'Brown';
      case AmbientPreset.rain:
        return 'Chuva';
      case AmbientPreset.pink:
        return 'Pink';
      case AmbientPreset.ocean:
        return 'Oceano';
    }
  }

  double get progress {
    if (activePreset.mode == TimerMode.stopwatch) {
      return (_displaySeconds % 60) / 60.0;
    }
    final total = _phaseDurationSeconds(activePreset, _phase);
    if (total <= 0) return 0.0;
    return ((total - _displaySeconds) / total).clamp(0.0, 1.0);
  }

  FormattedDigits get formattedDigits {
    final safe = math.max(0, _displaySeconds);
    if (_settings.showSeconds) {
      final hrs = math.min(99, safe ~/ 3600);
      final mins = (safe % 3600) ~/ 60;
      final secs = safe % 60;
      final h = hrs.toString().padLeft(2, '0');
      final m = mins.toString().padLeft(2, '0');
      final s = secs.toString().padLeft(2, '0');
      return FormattedDigits(
        hours: (h[0], h[1]),
        minutes: (m[0], m[1]),
        seconds: (s[0], s[1]),
      );
    }

    final totalMinutes = isCountdown ? (safe / 60).ceil() : safe ~/ 60;
    final hrs = math.min(99, totalMinutes ~/ 60);
    final mins = totalMinutes % 60;
    final h = hrs.toString().padLeft(2, '0');
    final m = mins.toString().padLeft(2, '0');
    return FormattedDigits(hours: (h[0], h[1]), minutes: (m[0], m[1]));
  }

  int _phaseDurationSeconds(PresetConfig preset, PomodoroPhase phase) {
    if (preset.mode == TimerMode.stopwatch) return 0;
    if (preset.mode == TimerMode.timer) {
      final mins = preset.id == 'custom-timer'
          ? _customTimerMinutes
          : preset.focusMinutes;
      return math.max(1, mins) * 60;
    }
    switch (phase) {
      case PomodoroPhase.shortBreak:
        return math.max(1, preset.shortBreakMinutes) * 60;
      case PomodoroPhase.longBreak:
        return math.max(1, preset.longBreakMinutes) * 60;
      case PomodoroPhase.focus:
        return math.max(1, preset.focusMinutes) * 60;
    }
  }

  ({String title, String body}) _phaseCompleteNotificationCopy(
    PresetConfig preset,
    PomodoroPhase completedPhase,
    int currentCycle,
  ) {
    if (preset.mode == TimerMode.pomodoro) {
      PomodoroPhase nextPhase = PomodoroPhase.focus;
      if (completedPhase == PomodoroPhase.focus) {
        nextPhase = currentCycle >= preset.cyclesBeforeLongBreak
            ? PomodoroPhase.longBreak
            : PomodoroPhase.shortBreak;
      }
      return (
        title:
            '${preset.name} — ${_phaseLabelFor(TimerMode.pomodoro, completedPhase)} concluído!',
        body: 'Próxima etapa: ${_phaseLabelFor(TimerMode.pomodoro, nextPhase)}.',
      );
    }
    return (
      title: '${preset.name} finalizado!',
      body: 'O tempo configurado chegou a 00:00.',
    );
  }

  List<FocusSession> _sanitizeSessions(Iterable<FocusSession> input) {
    final list = input.where((s) => s.id.isNotEmpty && s.durationSeconds > 0).toList()
      ..sort((a, b) => b.endedAt.compareTo(a.endedAt));
    return list;
  }

  void _touchUpdatedAt() {
    _updatedAt = DateTime.now().millisecondsSinceEpoch;
  }

  String _randomSuffix(int len) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return List.generate(len, (_) => chars[_rng.nextInt(chars.length)]).join();
  }

  void _creditFocusSeconds(int seconds, int nowMs) {
    if (seconds <= 0) return;
    final isFocusOrTracking =
        activePreset.mode != TimerMode.pomodoro || _phase == PomodoroPhase.focus;
    if (!isFocusOrTracking) return;

    final cleanNote = _sessionNote.trim().isNotEmpty ? _sessionNote.trim() : null;
    final draft = _activeSessionDraft;
    if (draft == null ||
        draft.groupId != activeGroup.id ||
        draft.mode != activePreset.mode) {
      _activeSessionDraft = ActiveSessionDraft(
        groupId: activeGroup.id,
        mode: activePreset.mode,
        startedAt: nowMs - seconds * 1000,
        elapsedSeconds: seconds,
        note: cleanNote,
      );
    } else {
      draft.elapsedSeconds += seconds;
      draft.note = cleanNote;
    }
  }

  void _creditElapsedSinceLastTick() {
    if (!_isRunning) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (isCountdown && _targetEndMs != null) {
      final remainingMs = math.max(0, _targetEndMs! - now);
      final next = (remainingMs / 1000).ceil();
      final delta = math.max(0, _displaySeconds - next);
      if (delta > 0) {
        _creditFocusSeconds(delta, now);
        _displaySeconds = next;
      }
    } else if (_stopwatchOriginMs != null) {
      final next = math.max(0, (now - _stopwatchOriginMs!) ~/ 1000);
      final delta = math.max(0, next - _displaySeconds);
      if (delta > 0) {
        _creditFocusSeconds(delta, now);
        _displaySeconds = next;
      }
    }
  }

  Future<void> _commitActiveSession({
    bool completedCycle = false,
    bool persist = true,
  }) async {
    if (!completedCycle) {
      _creditElapsedSinceLastTick();
    }
    final draft = _activeSessionDraft;
    if (draft == null) return;
    _activeSessionDraft = null;
    if (draft.elapsedSeconds < minCommitSeconds) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final rawNote = _sessionNote.trim().isNotEmpty
        ? _sessionNote.trim()
        : (draft.note ?? '').trim();
    final newSession = FocusSession(
      id: 'sess-$now-${_randomSuffix(4)}',
      groupId: draft.groupId,
      mode: draft.mode,
      startedAt: draft.startedAt,
      endedAt: now,
      durationSeconds: draft.elapsedSeconds,
      dateKey: getDateKey(DateTime.fromMillisecondsSinceEpoch(draft.startedAt)),
      completedCycle: completedCycle,
      note: rawNote.isNotEmpty ? rawNote : null,
    );

    _sessions = _sanitizeSessions([newSession, ..._sessions]);
    _touchUpdatedAt();
    if (persist) {
      _scheduleAutoSync();
      await _persistState();
    }
  }

  void _syncAmbientAndForeground() {
    _audio.syncAmbient(
      preset: _settings.ambientPreset,
      shouldPlay: isAmbientActive,
      volume: _settings.ambientVolume,
    );

    final keepAlive = _isRunning || isAmbientActive;
    final ambientTag = isAmbientActive
        ? 'Som ambiente: ${_ambientLabel(_settings.ambientPreset)}'
        : null;

    String body;
    if (_isRunning) {
      final stateText = activePreset.mode == TimerMode.pomodoro
          ? phaseLabel
          : 'Em andamento';
      body = ambientTag != null ? '$stateText · $ambientTag' : stateText;
    } else if (ambientTag != null) {
      body = 'Pausado · $ambientTag';
    } else {
      body = 'Pausado';
    }

    _foreground.sync(
      active: keepAlive,
      title: statusText,
      body: body,
      isRunning: _isRunning,
      isCountdown: isCountdown,
      showSkip: activePreset.mode == TimerMode.pomodoro,
      targetEndMs: _targetEndMs,
      stopwatchOriginMs: _stopwatchOriginMs,
    );
  }

  void _scheduleBackgroundPhaseNotification() {
    if (!_isRunning || !isCountdown || _targetEndMs == null) {
      _notifications.cancelScheduledPhaseEnd();
      return;
    }
    final copy = _phaseCompleteNotificationCopy(
      activePreset,
      _phase,
      _cycleCount,
    );
    _notifications.schedulePhaseEnd(
      title: copy.title,
      body: copy.body,
      fireAt: DateTime.fromMillisecondsSinceEpoch(_targetEndMs!),
    );
  }

  void _handleForegroundAction(ForegroundNotificationAction action) {
    switch (action) {
      case ForegroundNotificationAction.toggleRun:
        toggleRun();
      case ForegroundNotificationAction.skip:
        skipPhase();
      case ForegroundNotificationAction.stop:
        stopAllFromNotification();
    }
  }

  /// Stops active timer and turns off ambient audio (triggered from Android
  /// foreground notification "Parar" action).
  void stopAllFromNotification() {
    _commitActiveSession(completedCycle: false);
    _tickTimer?.cancel();
    _tickTimer = null;
    _isRunning = false;
    _targetEndMs = null;
    _stopwatchOriginMs = null;
    if (_settings.ambientPreset != AmbientPreset.off) {
      _settings = _settings.copyWith(ambientPreset: AmbientPreset.off);
      _touchUpdatedAt();
      _persistState();
    }
    _notifications.cancelScheduledPhaseEnd();
    _syncAmbientAndForeground();
    notifyListeners();
  }

  /// Builds a v2.1.0-compatible `PersistedState` JSON map.
  Map<String, dynamic> buildPersistedPayload() {
    return {
      'presets': _presets.map((p) => p.toJson()).toList(),
      'activePresetId': _activePresetId,
      'customTimerMinutes': _customTimerMinutes,
      'groups': _groups.map((g) => g.toJson()).toList(),
      'activeGroupId': _activeGroupId,
      'sessions': _sessions.map((s) => s.toJson()).toList(),
      'deletedSessionIds': _deletedSessionIds,
      'deletedGroupIds': _deletedGroupIds,
      'deletedPresetIds': _deletedPresetIds,
      'updatedAt': _updatedAt,
      'settings': _settings.toJson(),
    };
  }

  void _applyHydratedState(
    Map<String, dynamic> map, {
    required bool resetDisplay,
  }) {
    if (map['presets'] is List) {
      final customPresets = (map['presets'] as List)
          .whereType<Map<String, dynamic>>()
          .map(PresetConfig.fromJson)
          .where((p) => !p.builtIn)
          .toList();
      _presets = [...builtInPresets, ...customPresets];
    }

    if (map['groups'] is List) {
      final loadedGroups = (map['groups'] as List)
          .whereType<Map<String, dynamic>>()
          .map(FocusGroup.fromJson)
          .toList();
      if (loadedGroups.isNotEmpty) _groups = loadedGroups;
    }

    if (map['customTimerMinutes'] is num) {
      _customTimerMinutes = (map['customTimerMinutes'] as num)
          .toInt()
          .clamp(1, 180);
    }

    if (map['activePresetId'] is String &&
        _presets.any((p) => p.id == map['activePresetId'])) {
      _activePresetId = map['activePresetId'] as String;
    } else if (!_presets.any((p) => p.id == _activePresetId)) {
      _activePresetId = _presets.first.id;
    }

    if (map['activeGroupId'] is String &&
        _groups.any((g) => g.id == map['activeGroupId'])) {
      _activeGroupId = map['activeGroupId'] as String;
    } else if (!_groups.any((g) => g.id == _activeGroupId)) {
      _activeGroupId = _groups.first.id;
    }

    var loadedSessions = <FocusSession>[];
    if (map['sessions'] is List) {
      for (final raw in (map['sessions'] as List).whereType<Map<String, dynamic>>()) {
        final parsed = FocusSession.tryFromJson(raw);
        if (parsed != null) loadedSessions.add(parsed);
      }
    }

    // Legacy dailyHistory migration (matching v2.1.0)
    if (loadedSessions.isEmpty && map['dailyHistory'] is Map<String, dynamic>) {
      final daily = map['dailyHistory'] as Map<String, dynamic>;
      for (final entry in daily.entries) {
        final val = entry.value;
        if (val is Map<String, dynamic>) {
          final focused = (val['focusedSeconds'] as num?)?.toInt() ?? 0;
          if (focused >= minCommitSeconds) {
            final midday = DateTime.tryParse('${entry.key}T14:00:00');
            final endedAt = midday?.millisecondsSinceEpoch ?? 0;
            loadedSessions.add(
              FocusSession(
                id: 'migrated-${entry.key}',
                groupId: _groups.first.id,
                mode: TimerMode.pomodoro,
                startedAt: math.max(0, endedAt - focused * 1000),
                endedAt: endedAt,
                durationSeconds: focused,
                dateKey: entry.key,
                completedCycle: ((val['completedCycles'] as num?)?.toInt() ?? 0) > 0,
              ),
            );
          }
        }
      }
    }
    _sessions = _sanitizeSessions(loadedSessions);

    if (map['deletedSessionIds'] is List) {
      final rawIds = (map['deletedSessionIds'] as List).whereType<String>().toList();
      _deletedSessionIds = rawIds.length > 1000
          ? rawIds.sublist(rawIds.length - 1000)
          : rawIds;
    }

    if (map['deletedGroupIds'] is List) {
      final rawIds = (map['deletedGroupIds'] as List).whereType<String>().toList();
      _deletedGroupIds = rawIds.length > 200
          ? rawIds.sublist(rawIds.length - 200)
          : rawIds;
    }

    if (map['deletedPresetIds'] is List) {
      final rawIds = (map['deletedPresetIds'] as List).whereType<String>().toList();
      _deletedPresetIds = rawIds.length > 200
          ? rawIds.sublist(rawIds.length - 200)
          : rawIds;
    }

    if (map['updatedAt'] is num) {
      _updatedAt = (map['updatedAt'] as num).toInt();
    }

    if (map['settings'] is Map<String, dynamic>) {
      _settings = AppSettings.fromJson(map['settings'] as Map<String, dynamic>);
    }

    if (resetDisplay) {
      _displaySeconds = _phaseDurationSeconds(activePreset, _phase);
    }
  }

  Future<void> _restoreState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final perfName = prefs.getString(_prefPerfKey);
      if (perfName != null) {
        final match = PerformanceMode.values.where((m) => m.name == perfName);
        if (match.isNotEmpty) _performanceMode = match.first;
      }

      final raw = prefs.getString(_prefStateKey);
      if (raw != null && raw.isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        _applyHydratedState(map, resetDisplay: true);
      }

      if (_disposed) return;
      _syncInfo = await _gistSync.getConfig();
      if (_disposed) return;
      _syncAmbientAndForeground();
      notifyListeners();

      if (_syncInfo.connected && _syncInfo.autoSync) {
        unawaited(syncNow());
      }
    } catch (_) {
      // Ignore corrupt/empty prefs on first boot
    }
  }

  Future<void> _persistState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefStateKey, jsonEncode(buildPersistedPayload()));
    } catch (_) {
      // Ignore storage errors
    }
  }

  void _scheduleAutoSync() {
    if (_disposed || !_syncInfo.connected || !_syncInfo.autoSync) return;
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!_disposed) {
        unawaited(syncNow());
      }
    });
  }

  Future<bool> syncNow() async {
    if (_disposed || _syncInFlight) return false;
    _syncInFlight = true;
    _syncing = true;
    _syncError = null;
    notifyListeners();

    try {
      final res = await _gistSync.runSync(buildPersistedPayload());
      if (_disposed) return false;
      if (res.ok && res.mergedState != null) {
        _applyHydratedState(res.mergedState!, resetDisplay: false);
        _syncInfo = _syncInfo.copyWith(
          connected: true,
          gistId: res.gistId ?? _syncInfo.gistId,
          lastSyncedAt: res.lastSyncedAt ?? DateTime.now().millisecondsSinceEpoch,
        );
        await _persistState();
        _syncAmbientAndForeground();
        return true;
      }
      _syncError = res.error ?? 'Não foi possível sincronizar.';
      return false;
    } catch (_) {
      _syncError = 'Erro de conexão ao sincronizar.';
      return false;
    } finally {
      _syncInFlight = false;
      _syncing = false;
      notifyListeners();
    }
  }

  Future<bool> connectGitHubSync(String token, {String? gistId}) async {
    _syncError = null;
    _syncInfo = await _gistSync.saveConfig(
      token: token,
      gistId: gistId,
      setGistId: true,
    );
    notifyListeners();
    return syncNow();
  }

  Future<void> toggleAutoSync(bool enabled) async {
    _syncInfo = await _gistSync.saveConfig(autoSync: enabled);
    notifyListeners();
  }

  Future<void> disconnectGitHubSync() async {
    _autoSyncTimer?.cancel();
    _syncInfo = await _gistSync.clearConfig();
    _syncError = null;
    notifyListeners();
  }

  /// Smart-merges an imported JSON backup into local sessions & groups.
  void importBackupState(Map<String, dynamic> imported) {
    final sessionMap = <String, FocusSession>{};
    if (imported['sessions'] is List) {
      for (final raw in (imported['sessions'] as List).whereType<Map<String, dynamic>>()) {
        final parsed = FocusSession.tryFromJson(raw);
        if (parsed != null) sessionMap[parsed.id] = parsed;
      }
    }
    for (final s in _sessions) {
      sessionMap[s.id] = s;
    }

    final groupMap = <String, FocusGroup>{};
    if (imported['groups'] is List) {
      for (final raw in (imported['groups'] as List).whereType<Map<String, dynamic>>()) {
        if (raw['id'] is String && raw['name'] is String) {
          final parsed = FocusGroup.fromJson(raw);
          groupMap[parsed.id] = parsed;
        }
      }
    }
    for (final g in _groups) {
      groupMap[g.id] = g;
    }

    if (groupMap.isNotEmpty) {
      _groups = groupMap.values.toList();
    }
    _sessions = _sanitizeSessions(sessionMap.values);
    _touchUpdatedAt();
    _persistState();
    _scheduleAutoSync();
    notifyListeners();
  }

  void setWindowIdle(bool idle) {
    if (_isWindowIdle == idle) return;
    _isWindowIdle = idle;
    if (_isRunning) {
      if (!idle) {
        _syncClock(notifyIfUnchanged: false);
      }
      _scheduleNextTick();
    }
  }

  void dismissCompletionPrompt() {
    if (_completionPrompt == null) return;
    _completionPrompt = null;
    notifyListeners();
  }

  /// Flushes any active focus session draft (>= 5s) to disk immediately.
  /// Called before closing the desktop window so progress is never lost.
  Future<void> flushActiveSession() async {
    await _commitActiveSession(completedCycle: false);
  }

  void toggleRun() {
    if (_isRunning) {
      pause();
    } else {
      start();
    }
  }

  void start({bool playTapSound = true}) {
    if (_isRunning) return;
    _completionPrompt = null;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (isCountdown) {
      if (_displaySeconds <= 0) {
        _displaySeconds = _phaseDurationSeconds(activePreset, _phase);
      }
      _targetEndMs = now + _displaySeconds * 1000;
      _stopwatchOriginMs = null;
    } else {
      _stopwatchOriginMs = now - _displaySeconds * 1000;
      _targetEndMs = null;
    }
    _isRunning = true;
    if (playTapSound && _settings.soundEnabled) {
      _audio.playGlassTap(starting: true);
    }
    _scheduleNextTick();
    _scheduleBackgroundPhaseNotification();
    _syncAmbientAndForeground();
    notifyListeners();
  }

  void pause({bool playTapSound = true}) {
    if (!_isRunning) return;
    _syncClock(notifyIfUnchanged: false);
    _commitActiveSession(completedCycle: false);
    _isRunning = false;
    _targetEndMs = null;
    _stopwatchOriginMs = null;
    _tickTimer?.cancel();
    _tickTimer = null;
    if (playTapSound && _settings.soundEnabled) {
      _audio.playGlassTap(starting: false);
    }
    _notifications.cancelScheduledPhaseEnd();
    _syncAmbientAndForeground();
    notifyListeners();
  }

  void reset() {
    _completionPrompt = null;
    _commitActiveSession(completedCycle: false);
    _tickTimer?.cancel();
    _tickTimer = null;
    _isRunning = false;
    _targetEndMs = null;
    _stopwatchOriginMs = null;
    _displaySeconds = _phaseDurationSeconds(activePreset, _phase);
    if (_settings.soundEnabled) {
      _audio.playGlassTap(starting: false);
    }
    _notifications.cancelScheduledPhaseEnd();
    _syncAmbientAndForeground();
    notifyListeners();
  }

  void selectPhase(PomodoroPhase nextPhase) {
    if (activePreset.mode != TimerMode.pomodoro) return;
    _completionPrompt = null;
    _commitActiveSession(completedCycle: false);
    _tickTimer?.cancel();
    _tickTimer = null;
    _isRunning = false;
    _targetEndMs = null;
    _phase = nextPhase;
    _displaySeconds = _phaseDurationSeconds(activePreset, _phase);
    _notifications.cancelScheduledPhaseEnd();
    _syncAmbientAndForeground();
    notifyListeners();
  }

  void skipPhase({
    bool autoStart = false,
    bool playClickSound = true,
    bool commitDraft = true,
    String? nextCompletionPrompt,
  }) {
    _completionPrompt = nextCompletionPrompt;
    if (commitDraft) {
      _commitActiveSession(completedCycle: false);
    }
    if (activePreset.mode != TimerMode.pomodoro) {
      reset();
      return;
    }
    _tickTimer?.cancel();
    _tickTimer = null;
    _isRunning = false;
    _targetEndMs = null;

    if (_phase == PomodoroPhase.focus) {
      if (_cycleCount >= activePreset.cyclesBeforeLongBreak) {
        _phase = PomodoroPhase.longBreak;
      } else {
        _phase = PomodoroPhase.shortBreak;
      }
    } else {
      if (_phase == PomodoroPhase.longBreak) {
        _cycleCount = 1;
      } else {
        _cycleCount += 1;
      }
      _phase = PomodoroPhase.focus;
    }
    _displaySeconds = _phaseDurationSeconds(activePreset, _phase);
    if (playClickSound && _settings.soundEnabled) {
      _audio.playFlipTick();
    }
    if (autoStart) {
      start(playTapSound: false);
    } else {
      _notifications.cancelScheduledPhaseEnd();
      _syncAmbientAndForeground();
      notifyListeners();
    }
  }

  void selectPreset(String presetId) {
    if (presetId == _activePresetId) return;
    _completionPrompt = null;
    _commitActiveSession(completedCycle: false);
    _tickTimer?.cancel();
    _tickTimer = null;
    _isRunning = false;
    _targetEndMs = null;
    _stopwatchOriginMs = null;
    _activePresetId = presetId;
    _phase = PomodoroPhase.focus;
    _cycleCount = 1;
    _displaySeconds = _phaseDurationSeconds(activePreset, _phase);
    if (_settings.soundEnabled) {
      _audio.playFlipTick();
    }
    _notifications.cancelScheduledPhaseEnd();
    _syncAmbientAndForeground();
    _touchUpdatedAt();
    _persistState();
    _scheduleAutoSync();
    notifyListeners();
  }

  void updateCustomTimerMinutes(int minutes) {
    final clamped = minutes.clamp(1, 180);
    if (clamped == _customTimerMinutes) return;
    _customTimerMinutes = clamped;
    if (_activePresetId == 'custom-timer') {
      _commitActiveSession(completedCycle: false);
      _tickTimer?.cancel();
      _tickTimer = null;
      _isRunning = false;
      _targetEndMs = null;
      _displaySeconds = _customTimerMinutes * 60;
      _notifications.cancelScheduledPhaseEnd();
      _syncAmbientAndForeground();
    }
    _touchUpdatedAt();
    _persistState();
    _scheduleAutoSync();
    notifyListeners();
  }

  void addCustomPreset({
    required String name,
    required TimerMode mode,
    required int focusMinutes,
    required int shortBreakMinutes,
    required int longBreakMinutes,
    required int cyclesBeforeLongBreak,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    _commitActiveSession(completedCycle: false);

    final f = focusMinutes.clamp(1, 180);
    final s = shortBreakMinutes.clamp(1, 60);
    final l = longBreakMinutes.clamp(1, 90);
    final c = cyclesBeforeLongBreak.clamp(1, 8);

    final id = 'custom-${DateTime.now().millisecondsSinceEpoch}';
    final preset = PresetConfig(
      id: id,
      name: trimmed,
      description: mode == TimerMode.pomodoro ? '$f · $s · $l min' : '$f min',
      mode: mode,
      focusMinutes: f,
      shortBreakMinutes: mode == TimerMode.pomodoro ? s : 0,
      longBreakMinutes: mode == TimerMode.pomodoro ? l : 0,
      cyclesBeforeLongBreak: mode == TimerMode.pomodoro ? c : 1,
      builtIn: false,
    );

    _presets = [..._presets, preset];
    _activePresetId = id;
    _tickTimer?.cancel();
    _tickTimer = null;
    _isRunning = false;
    _targetEndMs = null;
    _stopwatchOriginMs = null;
    _phase = PomodoroPhase.focus;
    _cycleCount = 1;
    _displaySeconds = _phaseDurationSeconds(preset, _phase);
    _notifications.cancelScheduledPhaseEnd();
    _syncAmbientAndForeground();
    _touchUpdatedAt();
    _persistState();
    _scheduleAutoSync();
    notifyListeners();
  }

  void deleteCustomPreset(String presetId) {
    final target = _presets.where((p) => p.id == presetId && !p.builtIn);
    if (target.isEmpty) return;
    _presets = _presets.where((p) => p.id != presetId).toList();
    if (_activePresetId == presetId) {
      _commitActiveSession(completedCycle: false);
      _activePresetId = _presets.first.id;
      _phase = PomodoroPhase.focus;
      _cycleCount = 1;
      _isRunning = false;
      _targetEndMs = null;
      _stopwatchOriginMs = null;
      _tickTimer?.cancel();
      _tickTimer = null;
      _displaySeconds = _phaseDurationSeconds(activePreset, _phase);
      _notifications.cancelScheduledPhaseEnd();
      _syncAmbientAndForeground();
    }
    _deletedPresetIds = [..._deletedPresetIds, presetId];
    if (_deletedPresetIds.length > 200) {
      _deletedPresetIds = _deletedPresetIds.sublist(
        _deletedPresetIds.length - 200,
      );
    }
    _touchUpdatedAt();
    _persistState();
    _scheduleAutoSync();
    notifyListeners();
  }

  // Group CRUD & switching
  void selectGroup(String groupId) {
    if (groupId == _activeGroupId) return;
    _commitActiveSession(completedCycle: false);
    _activeGroupId = groupId;
    _touchUpdatedAt();
    _persistState();
    _scheduleAutoSync();
    notifyListeners();
  }

  void addGroup(String name, int colorHex) {
    final clean = name.trim();
    if (clean.isEmpty) return;
    final newGroup = FocusGroup(
      id: 'group-${DateTime.now().millisecondsSinceEpoch}-${_randomSuffix(3)}',
      name: clean,
      colorHex: colorHex,
    );
    _groups = [..._groups, newGroup];
    _commitActiveSession(completedCycle: false);
    _activeGroupId = newGroup.id;
    _touchUpdatedAt();
    _persistState();
    _scheduleAutoSync();
    notifyListeners();
  }

  void updateGroup(String id, {String? name, int? colorHex}) {
    _groups = _groups.map((g) {
      if (g.id != id) return g;
      final cleanName = name?.trim();
      return g.copyWith(
        name: (cleanName != null && cleanName.isNotEmpty) ? cleanName : g.name,
        colorHex: colorHex ?? g.colorHex,
      );
    }).toList();
    _touchUpdatedAt();
    _persistState();
    _scheduleAutoSync();
    notifyListeners();
  }

  void deleteGroup(String id) {
    if (_groups.length <= 1) return;
    final next = _groups.where((g) => g.id != id).toList();
    if (next.length == _groups.length) return;
    _groups = next;
    if (_activeGroupId == id) {
      _commitActiveSession(completedCycle: false);
      _activeGroupId = _groups.first.id;
    }
    _deletedGroupIds = [..._deletedGroupIds, id];
    if (_deletedGroupIds.length > 200) {
      _deletedGroupIds = _deletedGroupIds.sublist(_deletedGroupIds.length - 200);
    }
    _touchUpdatedAt();
    _persistState();
    _scheduleAutoSync();
    notifyListeners();
  }

  // Session CRUD
  void deleteSession(String sessionId) {
    _sessions = _sessions.where((s) => s.id != sessionId).toList();
    _deletedSessionIds = [..._deletedSessionIds, sessionId];
    if (_deletedSessionIds.length > 1000) {
      _deletedSessionIds = _deletedSessionIds.sublist(
        _deletedSessionIds.length - 1000,
      );
    }
    _touchUpdatedAt();
    _persistState();
    _scheduleAutoSync();
    notifyListeners();
  }

  void updateSessionNote(String sessionId, String note) {
    final clean = note.trim();
    _sessions = _sessions
        .map(
          (s) => s.id == sessionId
              ? s.copyWith(note: clean, clearNote: clean.isEmpty)
              : s,
        )
        .toList();
    _touchUpdatedAt();
    _persistState();
    _scheduleAutoSync();
    notifyListeners();
  }

  void setSessionNote(String note) {
    if (note == _sessionNote) return;
    _sessionNote = note;
    if (_activeSessionDraft != null) {
      final clean = note.trim();
      _activeSessionDraft!.note = clean.isNotEmpty ? clean : null;
    }
    notifyListeners();
  }

  void updateSettings(AppSettings next) {
    _settings = next;
    _touchUpdatedAt();
    _persistState();
    _scheduleAutoSync();
    if (_isRunning) {
      _scheduleNextTick();
    }
    _syncAmbientAndForeground();
    notifyListeners();
  }

  void setGlassTint(GlassTint tint) =>
      updateSettings(_settings.copyWith(glassTint: tint));

  void toggleShowSeconds() =>
      updateSettings(_settings.copyWith(showSeconds: !_settings.showSeconds));

  void toggleSound() =>
      updateSettings(_settings.copyWith(soundEnabled: !_settings.soundEnabled));

  void setPerformanceMode(PerformanceMode mode) {
    if (mode == _performanceMode) return;
    _performanceMode = mode;
    SharedPreferences.getInstance()
        .then((p) => p.setString(_prefPerfKey, mode.name))
        .catchError((_) => false);
    notifyListeners();
  }

  void resyncFromWallClock() {
    if (_isRunning) {
      _syncClock(notifyIfUnchanged: false);
      _scheduleNextTick();
    }
  }

  void _maybePlayFlipTick(int prevSeconds, int nextSeconds) {
    if (!_settings.soundEnabled || !_settings.flipSoundEnabled) return;
    final delta = (nextSeconds - prevSeconds).abs();
    if (delta == 0 || delta > 3) return;
    if (_settings.showSeconds) {
      _audio.playFlipTick();
    } else {
      final prevMin = isCountdown
          ? (prevSeconds / 60).ceil()
          : prevSeconds ~/ 60;
      final nextMin = isCountdown
          ? (nextSeconds / 60).ceil()
          : nextSeconds ~/ 60;
      if (prevMin != nextMin) {
        _audio.playFlipTick();
      }
    }
  }

  void _handlePhaseComplete({required bool alreadyNotifiedInBackground}) {
    final preset = activePreset;
    final completedPhase = _phase;
    final currentCycle = _cycleCount;

    _notifications.cancelScheduledPhaseEnd();

    if (_settings.soundEnabled && !alreadyNotifiedInBackground) {
      _audio.playPhaseComplete();
    }

    if (!alreadyNotifiedInBackground) {
      final copy = _phaseCompleteNotificationCopy(
        preset,
        completedPhase,
        currentCycle,
      );
      _notifications.notifyNow(title: copy.title, body: copy.body);
    }

    if (preset.mode == TimerMode.pomodoro) {
      if (completedPhase == PomodoroPhase.focus) {
        _commitActiveSession(completedCycle: true);
      }
      final completedLabel = _phaseLabelFor(TimerMode.pomodoro, completedPhase);
      skipPhase(
        autoStart: _settings.autoStartNextPhase,
        playClickSound: false,
        commitDraft: false,
        nextCompletionPrompt: _settings.autoStartNextPhase
            ? null
            : '$completedLabel concluído',
      );
      return;
    }

    _commitActiveSession(completedCycle: true);
    _syncAmbientAndForeground();
    notifyListeners();
  }

  void _scheduleNextTick() {
    _tickTimer?.cancel();
    if (!_isRunning) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final sleepByMinute = _isWindowIdle && !_settings.showSeconds;
    int delayMs;

    if (isCountdown && _targetEndMs != null) {
      final remainingMs = math.max(0, _targetEndMs! - now);
      if (remainingMs == 0) {
        delayMs = 16;
      } else if (sleepByMinute && remainingMs > 60000) {
        final modMinute = remainingMs % 60000;
        delayMs = modMinute == 0 ? 60000 : modMinute + 20;
      } else {
        final modSecond = remainingMs % 1000;
        delayMs = modSecond == 0 ? 1000 : modSecond + 15;
      }
    } else if (_stopwatchOriginMs != null) {
      final elapsedMs = math.max(0, now - _stopwatchOriginMs!);
      if (sleepByMinute) {
        delayMs = (60000 - (elapsedMs % 60000)) + 20;
      } else {
        delayMs = (1000 - (elapsedMs % 1000)) + 15;
      }
    } else {
      delayMs = 1000;
    }

    _tickTimer = Timer(Duration(milliseconds: delayMs.clamp(16, 60050)), () {
      _syncClock(notifyIfUnchanged: false);
      if (_isRunning) {
        _scheduleNextTick();
      }
    });
  }

  void _syncClock({required bool notifyIfUnchanged}) {
    if (!_isRunning) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final previous = _displaySeconds;

    if (isCountdown && _targetEndMs != null) {
      final remainingMs = _targetEndMs! - now;
      if (remainingMs <= 0) {
        if (previous > 0) {
          _creditFocusSeconds(previous, now);
        }
        final overshootMs = -remainingMs;
        final notifiedInBg =
            !kIsWeb && Platform.isAndroid && overshootMs > 2500;
        _displaySeconds = 0;
        _isRunning = false;
        _targetEndMs = null;
        _tickTimer?.cancel();
        _tickTimer = null;
        _handlePhaseComplete(alreadyNotifiedInBackground: notifiedInBg);
        return;
      }
      final next = (remainingMs / 1000).ceil();
      final delta = math.max(0, previous - next);
      if (delta > 0) {
        _creditFocusSeconds(delta, now);
      }
      _displaySeconds = next;
    } else if (_stopwatchOriginMs != null) {
      final next = math.max(0, (now - _stopwatchOriginMs!) ~/ 1000);
      final delta = math.max(0, next - previous);
      if (delta > 0) {
        _creditFocusSeconds(delta, now);
      }
      _displaySeconds = next;
    }

    if (_displaySeconds != previous) {
      _maybePlayFlipTick(previous, _displaySeconds);
      notifyListeners();
    } else if (notifyIfUnchanged) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _commitActiveSession(completedCycle: false);
    _autoSyncTimer?.cancel();
    _tickTimer?.cancel();
    _foreground.setActionHandler(null);
    _foreground.stop();
    _notifications.cancelScheduledPhaseEnd();
    _audio.dispose();
    super.dispose();
  }
}
