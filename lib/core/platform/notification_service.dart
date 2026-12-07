import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Abstract notification interface so [FlipClockEngine] remains cleanly testable.
abstract class FlipNotificationBackend {
  Future<void> notifyNow({required String title, required String body});
  Future<void> schedulePhaseEnd({
    required String title,
    required String body,
    required DateTime fireAt,
  });
  Future<void> cancelScheduledPhaseEnd();
}

/// No-op notification backend for unit/widget tests.
class NoopFlipNotificationBackend implements FlipNotificationBackend {
  const NoopFlipNotificationBackend();

  @override
  Future<void> notifyNow({required String title, required String body}) async {}

  @override
  Future<void> schedulePhaseEnd({
    required String title,
    required String body,
    required DateTime fireAt,
  }) async {}

  @override
  Future<void> cancelScheduledPhaseEnd() async {}
}

/// Cross-platform native notification service (Linux D-Bus, Windows Toast,
/// Android Channels + Scheduled background alerts).
class FlipNotificationService implements FlipNotificationBackend {
  FlipNotificationService({this.enabled = true});

  static const int _scheduledPhaseId = 1001;
  static const int _immediateId = 1002;
  static const String _androidChannelId = 'flipclock-timer';
  static const String _androidChannelName = 'Alertas do FlipClock';
  static const String _androidChannelDesc =
      'Avisos quando um ciclo Pomodoro ou Timer termina.';

  final bool enabled;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _initFailed = false;
  bool _tzInitialized = false;
  Future<bool>? _initFuture;

  Future<bool> _ensureInitialized() async {
    if (!enabled || kIsWeb || _initFailed) return false;
    if (_initialized) return true;
    if (_initFuture != null) return _initFuture!;

    _initFuture = () async {
      try {
        if (!_tzInitialized) {
          tz_data.initializeTimeZones();
          _tzInitialized = true;
        }

        const androidInit = AndroidInitializationSettings(
          '@mipmap/ic_launcher',
        );
        const linuxInit = LinuxInitializationSettings(
          defaultActionName: 'Abrir FlipClock',
        );
        const windowsInit = WindowsInitializationSettings(
          appName: 'FlipClock',
          appUserModelId: 'com.andre.flipclock',
          guid: 'a8e9c714-3b4d-4f2a-9e61-0c5b8d2f4e11',
        );

        const initSettings = InitializationSettings(
          android: androidInit,
          linux: linuxInit,
          windows: windowsInit,
        );

        await _plugin.initialize(settings: initSettings);

        if (Platform.isAndroid) {
          final androidPlugin = _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >();
          await androidPlugin?.requestNotificationsPermission();
          await androidPlugin?.createNotificationChannel(
            const AndroidNotificationChannel(
              _androidChannelId,
              _androidChannelName,
              description: _androidChannelDesc,
              importance: Importance.high,
            ),
          );
        }

        _initialized = true;
        return true;
      } catch (_) {
        _initFailed = true;
        return false;
      } finally {
        _initFuture = null;
      }
    }();

    return _initFuture!;
  }

  NotificationDetails _details() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        _androidChannelId,
        _androidChannelName,
        channelDescription: _androidChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
      ),
      linux: LinuxNotificationDetails(
        urgency: LinuxNotificationUrgency.normal,
      ),
      windows: WindowsNotificationDetails(),
    );
  }

  @override
  Future<void> notifyNow({required String title, required String body}) async {
    if (!await _ensureInitialized()) return;
    try {
      await _plugin.show(
        id: _immediateId,
        title: title,
        body: body,
        notificationDetails: _details(),
      );
    } catch (_) {
      // Ignore notification delivery errors
    }
  }

  @override
  Future<void> schedulePhaseEnd({
    required String title,
    required String body,
    required DateTime fireAt,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return;
    if (fireAt.isBefore(DateTime.now().add(const Duration(seconds: 1)))) return;
    if (!await _ensureInitialized()) return;

    try {
      await _plugin.cancel(id: _scheduledPhaseId);
      final scheduled = tz.TZDateTime.from(fireAt.toUtc(), tz.UTC);
      try {
        await _plugin.zonedSchedule(
          id: _scheduledPhaseId,
          title: title,
          body: body,
          scheduledDate: scheduled,
          notificationDetails: _details(),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        );
      } catch (_) {
        // Fallback when SCHEDULE_EXACT_ALARM is not granted on Android 14+
        await _plugin.zonedSchedule(
          id: _scheduledPhaseId,
          title: title,
          body: body,
          scheduledDate: scheduled,
          notificationDetails: _details(),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (_) {
      // Ignore scheduling errors
    }
  }

  @override
  Future<void> cancelScheduledPhaseEnd() async {
    if (kIsWeb || !Platform.isAndroid) return;
    if (!_initialized) return;
    try {
      await _plugin.cancel(id: _scheduledPhaseId);
    } catch (_) {
      // Ignore
    }
  }
}
