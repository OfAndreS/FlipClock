import 'dart:math' as math;

enum TimerMode { pomodoro, timer, stopwatch }

enum PomodoroPhase { focus, shortBreak, longBreak }

enum GlassTint {
  obsidian,
  aurora,
  frost,
  amber,
  amethyst,
  rose,
  emerald,
  graphite,
}

enum AmbientPreset { off, brown, rain, pink, ocean }

enum PerformanceMode { full, balanced, ultra }

enum ActivePanel { none, presets, ambient, stats, themes }

enum StatsPeriod { today, days7, days30, year1 }

String getDateKey([DateTime? date]) {
  final d = date ?? DateTime.now();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

String formatDurationShort(int totalSeconds) {
  final safe = math.max(0, totalSeconds);
  if (safe > 0 && safe < 60) {
    return '${safe}s';
  }
  final mins = safe ~/ 60;
  final hrs = mins ~/ 60;
  final remMins = mins % 60;
  if (hrs > 0) {
    return '${hrs}h ${remMins.toString().padLeft(2, '0')}m';
  }
  return '${remMins}m';
}

int parseHexColor(String? rawColor, {int fallback = 0xFF63A8FF}) {
  if (rawColor == null || rawColor.isEmpty) return fallback;
  final cleaned = rawColor.trim().replaceFirst('#', '');
  final hex = int.tryParse(cleaned, radix: 16);
  if (hex == null) return fallback;
  return cleaned.length <= 6 ? (0xFF000000 | hex) : hex;
}

String toHexColorString(int colorHex) =>
    '#${(colorHex & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

class FocusGroup {
  const FocusGroup({
    required this.id,
    required this.name,
    required this.colorHex,
  });

  final String id;
  final String name;
  final int colorHex;

  String get colorString => toHexColorString(colorHex);

  FocusGroup copyWith({String? name, int? colorHex}) {
    return FocusGroup(
      id: id,
      name: name ?? this.name,
      colorHex: colorHex ?? this.colorHex,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'color': colorString,
  };

  factory FocusGroup.fromJson(Map<String, dynamic> json) {
    return FocusGroup(
      id: json['id'] as String,
      name: json['name'] as String,
      colorHex: parseHexColor(json['color'] as String?),
    );
  }
}

class FocusSession {
  const FocusSession({
    required this.id,
    required this.groupId,
    required this.mode,
    required this.startedAt,
    required this.endedAt,
    required this.durationSeconds,
    required this.dateKey,
    required this.completedCycle,
    this.note,
  });

  final String id;
  final String groupId;
  final TimerMode mode;
  final int startedAt;
  final int endedAt;
  final int durationSeconds;
  final String dateKey;
  final bool completedCycle;
  final String? note;

  FocusSession copyWith({
    String? groupId,
    String? note,
    bool clearNote = false,
  }) {
    return FocusSession(
      id: id,
      groupId: groupId ?? this.groupId,
      mode: mode,
      startedAt: startedAt,
      endedAt: endedAt,
      durationSeconds: durationSeconds,
      dateKey: dateKey,
      completedCycle: completedCycle,
      note: clearNote ? null : (note ?? this.note),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'groupId': groupId,
    'mode': mode.name,
    'startedAt': startedAt,
    'endedAt': endedAt,
    'durationSeconds': durationSeconds,
    'dateKey': dateKey,
    'completedCycle': completedCycle,
    if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
  };

  static FocusSession? tryFromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final groupId = json['groupId'];
    final duration = json['durationSeconds'];
    final dateKey = json['dateKey'];
    if (id is! String ||
        id.isEmpty ||
        duration is! num ||
        duration <= 0 ||
        dateKey is! String ||
        dateKey.isEmpty) {
      return null;
    }

    final modeName = json['mode'] as String? ?? 'pomodoro';
    final mode = TimerMode.values.firstWhere(
      (m) => m.name == modeName,
      orElse: () => TimerMode.pomodoro,
    );
    final endedAt = (json['endedAt'] as num?)?.toInt() ?? 0;
    final durInt = duration.toInt();
    final startedAt =
        (json['startedAt'] as num?)?.toInt() ??
        math.max(0, endedAt - durInt * 1000);
    final rawNote = json['note'] is String ? (json['note'] as String).trim() : '';

    return FocusSession(
      id: id,
      groupId: groupId is String && groupId.isNotEmpty
          ? groupId
          : defaultGroups.first.id,
      mode: mode,
      startedAt: startedAt,
      endedAt: endedAt,
      durationSeconds: durInt,
      dateKey: dateKey,
      completedCycle: json['completedCycle'] as bool? ?? false,
      note: rawNote.isNotEmpty ? rawNote : null,
    );
  }
}

class ActiveSessionDraft {
  ActiveSessionDraft({
    required this.groupId,
    required this.mode,
    required this.startedAt,
    required this.elapsedSeconds,
    this.note,
  });

  final String groupId;
  final TimerMode mode;
  final int startedAt;
  int elapsedSeconds;
  String? note;
}

class SyncStatusInfo {
  const SyncStatusInfo({
    this.connected = false,
    this.maskedToken = '',
    this.gistId,
    this.autoSync = true,
    this.lastSyncedAt,
  });

  final bool connected;
  final String maskedToken;
  final String? gistId;
  final bool autoSync;
  final int? lastSyncedAt;

  SyncStatusInfo copyWith({
    bool? connected,
    String? maskedToken,
    String? gistId,
    bool clearGistId = false,
    bool? autoSync,
    int? lastSyncedAt,
    bool clearLastSyncedAt = false,
  }) {
    return SyncStatusInfo(
      connected: connected ?? this.connected,
      maskedToken: maskedToken ?? this.maskedToken,
      gistId: clearGistId ? null : (gistId ?? this.gistId),
      autoSync: autoSync ?? this.autoSync,
      lastSyncedAt: clearLastSyncedAt
          ? null
          : (lastSyncedAt ?? this.lastSyncedAt),
    );
  }
}

class SyncRunResult {
  const SyncRunResult({
    required this.ok,
    this.mergedState,
    this.gistId,
    this.lastSyncedAt,
    this.error,
  });

  final bool ok;
  final Map<String, dynamic>? mergedState;
  final String? gistId;
  final int? lastSyncedAt;
  final String? error;
}

class PresetConfig {
  const PresetConfig({
    required this.id,
    required this.name,
    required this.description,
    required this.mode,
    required this.focusMinutes,
    required this.shortBreakMinutes,
    required this.longBreakMinutes,
    required this.cyclesBeforeLongBreak,
    this.builtIn = true,
  });

  final String id;
  final String name;
  final String description;
  final TimerMode mode;
  final int focusMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int cyclesBeforeLongBreak;
  final bool builtIn;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'mode': mode.name,
    'focusMinutes': focusMinutes,
    'shortBreakMinutes': shortBreakMinutes,
    'longBreakMinutes': longBreakMinutes,
    'cyclesBeforeLongBreak': cyclesBeforeLongBreak,
    'builtIn': builtIn,
  };

  factory PresetConfig.fromJson(Map<String, dynamic> json) {
    final modeName = json['mode'] as String? ?? 'pomodoro';
    final mode = TimerMode.values.firstWhere(
      (m) => m.name == modeName,
      orElse: () => TimerMode.pomodoro,
    );
    return PresetConfig(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      mode: mode,
      focusMinutes: (json['focusMinutes'] as num?)?.toInt() ?? 25,
      shortBreakMinutes: (json['shortBreakMinutes'] as num?)?.toInt() ?? 5,
      longBreakMinutes: (json['longBreakMinutes'] as num?)?.toInt() ?? 15,
      cyclesBeforeLongBreak:
          (json['cyclesBeforeLongBreak'] as num?)?.toInt() ?? 4,
      builtIn: json['builtIn'] as bool? ?? false,
    );
  }
}

class AppSettings {
  const AppSettings({
    this.soundEnabled = true,
    this.flipSoundEnabled = true,
    this.showSeconds = false,
    this.autoStartNextPhase = false,
    this.glassTint = GlassTint.obsidian,
    this.ambientPreset = AmbientPreset.off,
    this.ambientVolume = 0.4,
    this.ambientOnlyWhileFocus = true,
  });

  final bool soundEnabled;
  final bool flipSoundEnabled;
  final bool showSeconds;
  final bool autoStartNextPhase;
  final GlassTint glassTint;
  final AmbientPreset ambientPreset;
  final double ambientVolume;
  final bool ambientOnlyWhileFocus;

  AppSettings copyWith({
    bool? soundEnabled,
    bool? flipSoundEnabled,
    bool? showSeconds,
    bool? autoStartNextPhase,
    GlassTint? glassTint,
    AmbientPreset? ambientPreset,
    double? ambientVolume,
    bool? ambientOnlyWhileFocus,
  }) {
    return AppSettings(
      soundEnabled: soundEnabled ?? this.soundEnabled,
      flipSoundEnabled: flipSoundEnabled ?? this.flipSoundEnabled,
      showSeconds: showSeconds ?? this.showSeconds,
      autoStartNextPhase: autoStartNextPhase ?? this.autoStartNextPhase,
      glassTint: glassTint ?? this.glassTint,
      ambientPreset: ambientPreset ?? this.ambientPreset,
      ambientVolume: ambientVolume ?? this.ambientVolume,
      ambientOnlyWhileFocus:
          ambientOnlyWhileFocus ?? this.ambientOnlyWhileFocus,
    );
  }

  Map<String, dynamic> toJson() => {
    'soundEnabled': soundEnabled,
    'flipSoundEnabled': flipSoundEnabled,
    'showSeconds': showSeconds,
    'autoStartNextPhase': autoStartNextPhase,
    'themeId': 'liquid-glass',
    'glassTint': glassTint.name,
    'ambientPreset': ambientPreset.name,
    'ambientVolume': ambientVolume,
    'ambientOnlyWhileFocus': ambientOnlyWhileFocus,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final tintName = json['glassTint'] as String?;
    final ambientName = json['ambientPreset'] as String?;
    return AppSettings(
      soundEnabled: json['soundEnabled'] as bool? ?? true,
      flipSoundEnabled: json['flipSoundEnabled'] as bool? ?? true,
      showSeconds: json['showSeconds'] as bool? ?? false,
      autoStartNextPhase: json['autoStartNextPhase'] as bool? ?? false,
      glassTint: GlassTint.values.firstWhere(
        (t) => t.name == tintName,
        orElse: () => GlassTint.obsidian,
      ),
      ambientPreset: AmbientPreset.values.firstWhere(
        (a) => a.name == ambientName,
        orElse: () => AmbientPreset.off,
      ),
      ambientVolume: ((json['ambientVolume'] as num?)?.toDouble() ?? 0.4).clamp(
        0.0,
        1.0,
      ),
      ambientOnlyWhileFocus: json['ambientOnlyWhileFocus'] as bool? ?? true,
    );
  }
}

class FormattedDigits {
  const FormattedDigits({
    required this.hours,
    required this.minutes,
    this.seconds,
  });

  final (String, String) hours;
  final (String, String) minutes;
  final (String, String)? seconds;

  bool get hasSeconds => seconds != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FormattedDigits &&
          hours == other.hours &&
          minutes == other.minutes &&
          seconds == other.seconds;

  @override
  int get hashCode => Object.hash(hours, minutes, seconds);
}

const List<int> groupColorPalette = [
  0xFF63A8FF, // Sapphire
  0xFFA77DFF, // Amethyst
  0xFF4EE0A6, // Emerald
  0xFFF5A958, // Amber
  0xFFF47CA0, // Rose
  0xFF4BD5E6, // Cyan
  0xFFF27457, // Coral
  0xFFB4C0D4, // Silver
];

const List<FocusGroup> defaultGroups = [
  FocusGroup(id: 'group-work', name: 'Trabalho', colorHex: 0xFF63A8FF),
  FocusGroup(id: 'group-study', name: 'Estudando', colorHex: 0xFFA77DFF),
  FocusGroup(id: 'group-personal', name: 'Pessoal', colorHex: 0xFF4EE0A6),
  FocusGroup(id: 'group-reading', name: 'Leitura', colorHex: 0xFFF5A958),
];

const List<PresetConfig> builtInPresets = [
  PresetConfig(
    id: 'pomodoro-classic',
    name: 'Pomodoro',
    description: '25 · 5 · 15 min',
    mode: TimerMode.pomodoro,
    focusMinutes: 25,
    shortBreakMinutes: 5,
    longBreakMinutes: 15,
    cyclesBeforeLongBreak: 4,
  ),
  PresetConfig(
    id: 'deep-work',
    name: 'Deep Work',
    description: '50 · 10 · 20 min',
    mode: TimerMode.pomodoro,
    focusMinutes: 50,
    shortBreakMinutes: 10,
    longBreakMinutes: 20,
    cyclesBeforeLongBreak: 2,
  ),
  PresetConfig(
    id: 'quick-sprint',
    name: 'Sprint',
    description: '15 · 3 · 10 min',
    mode: TimerMode.pomodoro,
    focusMinutes: 15,
    shortBreakMinutes: 3,
    longBreakMinutes: 10,
    cyclesBeforeLongBreak: 4,
  ),
  PresetConfig(
    id: 'custom-timer',
    name: 'Timer',
    description: 'Personalizado',
    mode: TimerMode.timer,
    focusMinutes: 10,
    shortBreakMinutes: 0,
    longBreakMinutes: 0,
    cyclesBeforeLongBreak: 1,
  ),
  PresetConfig(
    id: 'stopwatch',
    name: 'Cronômetro',
    description: 'Progressivo',
    mode: TimerMode.stopwatch,
    focusMinutes: 0,
    shortBreakMinutes: 0,
    longBreakMinutes: 0,
    cyclesBeforeLongBreak: 1,
  ),
];
