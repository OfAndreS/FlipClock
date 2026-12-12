import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flipclock/core/audio/flip_audio_service.dart';
import 'package:flipclock/core/audio/sound_synthesizer.dart';
import 'package:flipclock/core/engine/flip_clock_engine.dart';
import 'package:flipclock/core/models/flipclock_models.dart';
import 'package:flipclock/core/platform/android_foreground_service.dart';
import 'package:flipclock/core/platform/gist_sync_service.dart';
import 'package:flipclock/core/platform/notification_service.dart';
import 'package:flipclock/core/utils/report_export.dart';
import 'package:flipclock/main.dart';

class _SpyAudioBackend implements FlipAudioBackend {
  int flipTicks = 0;
  int startTaps = 0;
  int pauseTaps = 0;
  int phaseCompletes = 0;
  AmbientPreset lastAmbientPreset = AmbientPreset.off;
  bool lastAmbientPlaying = false;
  double lastAmbientVolume = 0;

  @override
  void playFlipTick() => flipTicks++;

  @override
  void playGlassTap({required bool starting}) {
    if (starting) {
      startTaps++;
    } else {
      pauseTaps++;
    }
  }

  @override
  void playPhaseComplete() => phaseCompletes++;

  @override
  void playSubtaskDone() {}

  @override
  void syncAmbient({
    required AmbientPreset preset,
    required bool shouldPlay,
    required double volume,
  }) {
    lastAmbientPreset = preset;
    lastAmbientPlaying = shouldPlay;
    lastAmbientVolume = volume;
  }

  @override
  void dispose() {}
}

class _SpyNotificationBackend implements FlipNotificationBackend {
  int immediateCount = 0;
  int scheduleCount = 0;
  int cancelCount = 0;

  @override
  Future<void> notifyNow({required String title, required String body}) async {
    immediateCount++;
  }

  @override
  Future<void> schedulePhaseEnd({
    required String title,
    required String body,
    required DateTime fireAt,
  }) async {
    scheduleCount++;
  }

  @override
  Future<void> cancelScheduledPhaseEnd() async {
    cancelCount++;
  }
}

class _SpyForegroundBridge implements AndroidForegroundBridge {
  void Function(ForegroundNotificationAction action)? handler;
  bool lastActive = false;
  bool lastIsRunning = false;
  int stopCalls = 0;

  @override
  void setActionHandler(
    void Function(ForegroundNotificationAction action)? cb,
  ) {
    handler = cb;
  }

  @override
  Future<void> sync({
    required bool active,
    required String title,
    required String body,
    required bool isRunning,
    required bool isCountdown,
    required bool showSkip,
    int? targetEndMs,
    int? stopwatchOriginMs,
  }) async {
    lastActive = active;
    lastIsRunning = isRunning;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    lastActive = false;
  }
}

void _expectValidWav(Uint8List wav, {required int expectedChannels}) {
  expect(wav.length, greaterThan(44));
  expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
  expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
  expect(String.fromCharCodes(wav.sublist(12, 16)), 'fmt ');
  expect(String.fromCharCodes(wav.sublist(36, 40)), 'data');
  final bd = ByteData.sublistView(wav);
  expect(bd.getUint16(22, Endian.little), expectedChannels);
  expect(bd.getUint16(34, Endian.little), 16);
  var nonZero = false;
  for (var i = 44; i + 1 < wav.length; i += 2) {
    if (bd.getInt16(i, Endian.little) != 0) {
      nonZero = true;
      break;
    }
  }
  expect(nonZero, isTrue);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('SoundSynthesizer generates valid non-silent WAV buffers for all SFX and ambient presets', () {
    _expectValidWav(SoundSynthesizer.generateFlipTickWav(), expectedChannels: 1);
    _expectValidWav(
      SoundSynthesizer.generateGlassTapWav(starting: true),
      expectedChannels: 1,
    );
    _expectValidWav(
      SoundSynthesizer.generateGlassTapWav(starting: false),
      expectedChannels: 1,
    );
    _expectValidWav(
      SoundSynthesizer.generatePhaseCompleteWav(),
      expectedChannels: 1,
    );
    _expectValidWav(
      SoundSynthesizer.generateSubtaskDoneWav(),
      expectedChannels: 1,
    );

    for (final preset in AmbientPreset.values) {
      if (preset == AmbientPreset.off) {
        expect(SoundSynthesizer.generateAmbientWav(preset), isEmpty);
      } else {
        final wav = SoundSynthesizer.generateAmbientWav(preset);
        _expectValidWav(wav, expectedChannels: 2);
        if (preset == AmbientPreset.rain) {
          // 10-second stereo @ 24kHz 16-bit = 960,044 bytes
          expect(wav.length, 44 + 24000 * 10 * 2 * 2);
        }
      }
    }
  });

  test('GistSyncService.mergeStates respects tombstones and newer-wins metadata', () {
    final local = {
      'updatedAt': 1000,
      'activeGroupId': 'group-work',
      'presets': [
        {'id': 'custom-keep', 'name': 'Custom Keep', 'mode': 'pomodoro'},
      ],
      'groups': [
        {'id': 'group-work', 'name': 'Trabalho', 'color': '#63a8ff'},
        {'id': 'group-old', 'name': 'Antigo', 'color': '#4ee0a6'},
      ],
      'sessions': [
        {
          'id': 's-local',
          'groupId': 'group-work',
          'mode': 'pomodoro',
          'startedAt': 900,
          'endedAt': 1500,
          'durationSeconds': 600,
          'dateKey': '2026-12-07',
          'completedCycle': true,
          'note': 'Nota antiga local',
        },
        {
          'id': 's-deleted-remotely',
          'groupId': 'group-work',
          'mode': 'timer',
          'startedAt': 100,
          'endedAt': 200,
          'durationSeconds': 100,
          'dateKey': '2026-12-06',
          'completedCycle': true,
        },
      ],
      'deletedSessionIds': <String>[],
      'deletedGroupIds': <String>[],
      'deletedPresetIds': ['custom-deleted'],
      'settings': {'glassTint': 'obsidian', 'showSeconds': false},
    };

    final remote = {
      'updatedAt': 2000,
      'activeGroupId': 'group-study',
      'presets': [
        {'id': 'custom-keep', 'name': 'Custom Keep v2', 'mode': 'pomodoro'},
        {'id': 'custom-deleted', 'name': 'Deleted Preset', 'mode': 'timer'},
      ],
      'groups': [
        {'id': 'group-work', 'name': 'Trabalho Pro', 'color': '#63a8ff'},
        {'id': 'group-study', 'name': 'Estudo', 'color': '#a77dff'},
      ],
      'sessions': [
        {
          'id': 's-local',
          'groupId': 'group-work',
          'mode': 'pomodoro',
          'startedAt': 900,
          'endedAt': 1500,
          'durationSeconds': 600,
          'dateKey': '2026-12-07',
          'completedCycle': true,
          'note': 'Nota editada no remoto',
        },
        {
          'id': 's-remote',
          'groupId': 'group-study',
          'mode': 'pomodoro',
          'startedAt': 2000,
          'endedAt': 3500,
          'durationSeconds': 1500,
          'dateKey': '2026-12-07',
          'completedCycle': true,
        },
      ],
      'deletedSessionIds': ['s-deleted-remotely'],
      'deletedGroupIds': ['group-old'],
      'deletedPresetIds': <String>[],
      'settings': {'glassTint': 'aurora', 'showSeconds': true},
    };

    final merged = GistSyncService.mergeStates(local, remote);
    final sessions = (merged['sessions'] as List).cast<Map<String, dynamic>>();
    final groups = (merged['groups'] as List).cast<Map<String, dynamic>>();
    final presets = (merged['presets'] as List).cast<Map<String, dynamic>>();

    expect(sessions.map((s) => s['id']).toList(), ['s-remote', 's-local']);
    expect(
      sessions.firstWhere((s) => s['id'] == 's-local')['note'],
      'Nota editada no remoto',
    );
    expect(presets.map((p) => p['id']).toList(), ['custom-keep']);
    expect(presets.first['name'], 'Custom Keep v2');
    expect(merged['deletedPresetIds'], contains('custom-deleted'));
    expect(groups.map((g) => g['id']).toSet(), {'group-work', 'group-study'});
    expect(
      groups.firstWhere((g) => g['id'] == 'group-work')['name'],
      'Trabalho Pro',
    );
    expect((merged['settings'] as Map)['glassTint'], 'aurora');
    expect(merged['activeGroupId'], 'group-study');
  });

  test('CSV and Markdown report exporters produce v2.1.0-compatible outputs', () {
    final now = DateTime(2026, 12, 7, 10, 30).millisecondsSinceEpoch;
    final sessions = [
      FocusSession(
        id: 'sess-1',
        groupId: 'group-work',
        mode: TimerMode.pomodoro,
        startedAt: now - 1500 * 1000,
        endedAt: now,
        durationSeconds: 1500,
        dateKey: '2026-12-07',
        completedCycle: true,
        note: 'Refatorar motor, fase 4',
      ),
    ];

    final csv = buildCsvReport(sessions, defaultGroups);
    expect(csv.startsWith('\uFEFFdata,inicio,fim,grupo,modo,duracao_segundos,duracao_minutos,nota'), isTrue);
    expect(csv, contains('"Refatorar motor, fase 4"'));
    expect(csv, contains('25.00'));

    final md = buildMarkdownReport(
      rangeLabel: 'Hoje',
      filterLabel: 'Todos os grupos',
      totalSeconds: 1500,
      avgDailySeconds: 1500,
      streakDays: 3,
      bestShift: 'Manhã',
      bestWeekdayLabel: 'Segunda',
      deltaPct: 25,
      bestDayLabel: '25m · 07/12',
      longestStreak: 5,
      bestMonthLabel: '25m · Dez/26',
      distribution: const [(name: 'Trabalho', seconds: 1500, pct: 100)],
      buckets: const [(tooltipTitle: '09h–12h', totalSeconds: 1500)],
      sessions: sessions,
      groups: defaultGroups,
    );
    expect(md, contains('# Relatório FlipClock — Hoje'));
    expect(md, contains('Refatorar motor, fase 4'));
    expect(md, contains('| Trabalho | 25m | 100% |'));
  });

  test('FlipClockEngine manages groups, sessions, tombstones, and JSON backup import', () {
    final engine = FlipClockEngine();
    addTearDown(engine.dispose);

    // Add, rename, recolor, and delete group
    final initialCount = engine.groups.length;
    engine.addGroup('Faculdade', 0xFF4BD5E6);
    expect(engine.groups.length, initialCount + 1);
    final addedId = engine.activeGroup.id;
    expect(engine.activeGroup.name, 'Faculdade');

    engine.updateGroup(addedId, name: 'Pós-graduação', colorHex: 0xFFF47CA0);
    expect(engine.activeGroup.name, 'Pós-graduação');
    expect(engine.activeGroup.colorHex, 0xFFF47CA0);

    engine.deleteGroup(addedId);
    expect(engine.groups.length, initialCount);
    expect(engine.deletedGroupIds, contains(addedId));

    // Import backup JSON & edit/delete session with tombstone
    engine.importBackupState({
      'sessions': [
        {
          'id': 'sess-imported-1',
          'groupId': 'group-work',
          'mode': 'pomodoro',
          'startedAt': 1700000000000,
          'endedAt': 1700001500000,
          'durationSeconds': 1500,
          'dateKey': '2026-12-07',
          'completedCycle': true,
          'note': 'Nota inicial',
        },
      ],
    });
    expect(engine.sessions.length, 1);
    expect(engine.sessions.first.note, 'Nota inicial');

    engine.updateSessionNote('sess-imported-1', 'Nota atualizada');
    expect(engine.sessions.first.note, 'Nota atualizada');

    final payload = engine.buildPersistedPayload();
    expect((payload['sessions'] as List).length, 1);

    engine.deleteSession('sess-imported-1');
    expect(engine.sessions, isEmpty);
    expect(engine.deletedSessionIds, contains('sess-imported-1'));
  });

  test('FlipClockEngine formats digits and ticks progress even without seconds', () async {
    final engine = FlipClockEngine();
    addTearDown(engine.dispose);

    expect(engine.showSeconds, isFalse);
    expect(engine.formattedDigits.hours, ('0', '0'));
    expect(engine.formattedDigits.minutes, ('2', '5'));
    expect(engine.formattedDigits.seconds, isNull);

    engine.toggleShowSeconds();
    expect(engine.formattedDigits.seconds, ('0', '0'));

    engine.toggleShowSeconds();
    engine.selectPreset('stopwatch');
    expect(engine.progress, 0.0);

    engine.start();
    await Future<void>.delayed(const Duration(milliseconds: 1150));
    expect(engine.displaySeconds, greaterThanOrEqualTo(1));
    expect(engine.progress, greaterThan(0.0));
    engine.pause();

    engine.addCustomPreset(
      name: 'Estudo',
      mode: TimerMode.pomodoro,
      focusMinutes: 40,
      shortBreakMinutes: 8,
      longBreakMinutes: 20,
      cyclesBeforeLongBreak: 3,
    );
    expect(engine.activePreset.name, 'Estudo');
    expect(engine.formattedDigits.minutes, ('4', '0'));
  });

  test('FlipClockEngine coordinates audio, ambient focus gating, notifications, and foreground actions', () {
    final audio = _SpyAudioBackend();
    final notifications = _SpyNotificationBackend();
    final foreground = _SpyForegroundBridge();

    final engine = FlipClockEngine(
      audio: audio,
      notifications: notifications,
      foreground: foreground,
    );
    addTearDown(engine.dispose);

    engine.updateSettings(
      engine.settings.copyWith(
        ambientPreset: AmbientPreset.rain,
        ambientVolume: 0.6,
        ambientOnlyWhileFocus: true,
      ),
    );
    expect(audio.lastAmbientPreset, AmbientPreset.rain);
    expect(audio.lastAmbientPlaying, isFalse);
    expect(foreground.lastActive, isFalse);

    engine.start();
    expect(audio.startTaps, 1);
    expect(audio.lastAmbientPlaying, isTrue);
    expect(audio.lastAmbientVolume, 0.6);
    expect(notifications.scheduleCount, 1);
    expect(foreground.lastActive, isTrue);
    expect(foreground.lastIsRunning, isTrue);

    foreground.handler!(ForegroundNotificationAction.skip);
    expect(engine.phase, PomodoroPhase.shortBreak);
    expect(audio.flipTicks, 1);
    expect(audio.lastAmbientPlaying, isFalse);
    expect(notifications.cancelCount, greaterThanOrEqualTo(1));

    engine.updateSettings(
      engine.settings.copyWith(ambientOnlyWhileFocus: false),
    );
    expect(audio.lastAmbientPlaying, isTrue);
    expect(foreground.lastActive, isTrue);

    foreground.handler!(ForegroundNotificationAction.stop);
    expect(engine.isRunning, isFalse);
    expect(engine.settings.ambientPreset, AmbientPreset.off);
    expect(audio.lastAmbientPlaying, isFalse);
    expect(foreground.lastActive, isFalse);
  });

  testWidgets('FlipClockApp renders dock, Presets, Themes, StatsOverlay, Group Manager and SyncSheet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(920, 660);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const FlipClockApp());
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.textContaining('Pomodoro'), findsOneWidget);
    expect(find.text('Trabalho'), findsOneWidget);

    // Expand control dock
    await tester.tap(find.byTooltip('Abrir controles'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    // Open Presets drawer
    await tester.tap(find.byTooltip('Modos e Presets'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.text('Modos'), findsOneWidget);
    expect(find.text('Cronômetro'), findsOneWidget);

    // Open Themes drawer and switch to Amber
    await tester.tap(find.byTooltip('Cores e Opções'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.text('Liquid Glass'), findsOneWidget);
    expect(find.text('Amber'), findsOneWidget);

    await tester.tap(find.text('Amber'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Open full-window StatsOverlay
    await tester.tap(find.byTooltip('Estatísticas e Grupos'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.text('Estatísticas'), findsOneWidget);
    expect(find.text('7 dias'), findsOneWidget);
    expect(find.text('1 ano'), findsOneWidget);
    expect(find.text('Sessões recentes'), findsOneWidget);

    // Toggle GitHub Gist SyncSheet inside StatsOverlay
    await tester.tap(find.byTooltip('Configurar sincronização GitHub Gist'));
    await tester.pump();
    expect(find.text('Sincronização GitHub Gist (Privado)'), findsOneWidget);

    // Close StatsOverlay back to clock
    await tester.tap(find.byTooltip('Voltar ao relógio (Esc)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    expect(find.text('Estatísticas'), findsNothing);
  });

  testWidgets('FlipClockApp adapts cleanly to narrow mobile portrait (360x780) and landscape (780x360)', (
    tester,
  ) async {
    // Portrait phone
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const FlipClockApp());
    await tester.pump(const Duration(milliseconds: 50));

    // Narrow layout moves note below clock
    expect(find.text('Adicionar nota da sessão...'), findsOneWidget);

    // Expanding full 9-button dock on 360px portrait must not overflow
    await tester.tap(find.byTooltip('Abrir controles'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(tester.takeException(), isNull);

    // Open StatsOverlay on narrow portrait & tap a bar in Atividade
    await tester.tap(find.byTooltip('Estatísticas e Grupos'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    expect(find.text('Estatísticas'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Close StatsOverlay and rotate to landscape desk-clock
    await tester.tap(find.byTooltip('Voltar ao relógio (Esc)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));

    tester.view.physicalSize = const Size(780, 360);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Keyboard shortcuts are disabled while typing in TextFields and resume afterwards', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(920, 660);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const FlipClockApp());
    await tester.pump(const Duration(milliseconds: 50));

    // Expand dock so we can observe Play/Pause tooltip state
    await tester.tap(find.byTooltip('Abrir controles'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.byTooltip('Iniciar (Espaço)'), findsOneWidget);

    // 1. Inline session note TextField in WindowTopBar (next to Group pill)
    // Must respond immediately without DragToMoveArea's 300ms double-tap delay
    final noteBtn = find.byTooltip('Adicionar nota rápida à sessão');
    expect(noteBtn, findsOneWidget);
    await tester.tap(noteBtn);
    await tester.pump();
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);

    // Pressing Space or R while focused in TextField must NOT toggle/reset the clock
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(find.byTooltip('Iniciar (Espaço)'), findsOneWidget);
    expect(find.byTooltip('Pausar (Espaço)'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.pump();
    expect(find.byTooltip('Iniciar (Espaço)'), findsOneWidget);

    // Pressing Escape while typing should exit the note field without collapsing the dock
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.byType(TextField), findsNothing);
    expect(find.byTooltip('Iniciar (Espaço)'), findsOneWidget);

    // After exiting TextField, Space shortcut must work again
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(find.byTooltip('Pausar (Espaço)'), findsOneWidget);

    // Pause again via Space
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(find.byTooltip('Iniciar (Espaço)'), findsOneWidget);

    // 2. New preset TextField inside Presets drawer
    await tester.tap(find.byTooltip('Modos e Presets'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    await tester.tap(find.text('Novo'));
    await tester.pump();

    final presetNameField = find.widgetWithText(TextField, 'Nome do preset...');
    expect(presetNameField, findsOneWidget);
    await tester.tap(presetNameField);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(find.byTooltip('Iniciar (Espaço)'), findsOneWidget);
    expect(find.byTooltip('Pausar (Espaço)'), findsNothing);

    // Escape unfocuses the field first instead of closing the Presets drawer
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('Modos'), findsOneWidget);

    // Second Escape closes the Presets drawer
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.text('Modos'), findsNothing);

    // 3. StatsOverlay group creation TextField
    await tester.tap(find.byTooltip('Estatísticas e Grupos'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    expect(find.text('Estatísticas'), findsOneWidget);

    await tester.tap(find.text('Grupo'));
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);

    // Pressing Space / R while typing a group name must not toggle clock
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.pump();

    // Pressing Escape while typing a new group name must unfocus instead of closing StatsOverlay
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    expect(find.text('Estatísticas'), findsOneWidget);

    // Second Escape closes StatsOverlay back to clock
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    expect(find.text('Estatísticas'), findsNothing);
    expect(find.byTooltip('Iniciar (Espaço)'), findsOneWidget);
  });

  test('FlipClockEngine records preset tombstones and safely handles flush/dispose', () async {
    final engine = FlipClockEngine();

    engine.addCustomPreset(
      name: 'Temp Preset',
      mode: TimerMode.timer,
      focusMinutes: 12,
      shortBreakMinutes: 0,
      longBreakMinutes: 0,
      cyclesBeforeLongBreak: 1,
    );
    final customId = engine.activePreset.id;
    engine.deleteCustomPreset(customId);
    expect(engine.deletedPresetIds, contains(customId));
    expect(
      engine.buildPersistedPayload()['deletedPresetIds'],
      contains(customId),
    );

    await engine.flushActiveSession();
    engine.dispose();
    // Calling notifyListeners after dispose must be a safe no-op
    expect(() => engine.notifyListeners(), returnsNormally);
  });
}
