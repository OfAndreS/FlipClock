import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Actions triggered by the user from the Android Foreground Service
/// notification buttons (Pausar / Retomar / Pular / Parar).
enum ForegroundNotificationAction { toggleRun, skip, stop }

/// Abstract foreground-service bridge for Android background execution.
abstract class AndroidForegroundBridge {
  void setActionHandler(void Function(ForegroundNotificationAction action)? cb);

  Future<void> sync({
    required bool active,
    required String title,
    required String body,
    required bool isRunning,
    required bool isCountdown,
    required bool showSkip,
    int? targetEndMs,
    int? stopwatchOriginMs,
  });

  Future<void> stop();
}

/// No-op implementation for Desktop, Web, and unit/widget tests.
class NoopAndroidForegroundBridge implements AndroidForegroundBridge {
  const NoopAndroidForegroundBridge();

  @override
  void setActionHandler(
    void Function(ForegroundNotificationAction action)? cb,
  ) {}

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
  }) async {}

  @override
  Future<void> stop() async {}
}

/// MethodChannel client for `FlipClockForegroundService.kt` on Android.
///
/// Keeps the Flutter process and native SoLoud audio alive when the screen turns
/// off, shows a live chronometer notification in the status bar / lock screen,
/// and forwards notification control taps back into [FlipClockEngine].
class AndroidForegroundServiceClient implements AndroidForegroundBridge {
  AndroidForegroundServiceClient() {
    if (!kIsWeb && Platform.isAndroid) {
      _channel.setMethodCallHandler(_handleNativeCall);
    }
  }

  static const MethodChannel _channel = MethodChannel(
    'com.andre.flipclock/foreground',
  );

  void Function(ForegroundNotificationAction action)? _actionHandler;
  bool _isStarted = false;

  @override
  void setActionHandler(
    void Function(ForegroundNotificationAction action)? cb,
  ) {
    _actionHandler = cb;
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onAction') {
      final raw = call.arguments as String?;
      switch (raw) {
        case 'toggleRun':
          _actionHandler?.call(ForegroundNotificationAction.toggleRun);
        case 'skip':
          _actionHandler?.call(ForegroundNotificationAction.skip);
        case 'stop':
          _actionHandler?.call(ForegroundNotificationAction.stop);
      }
    }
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
    if (kIsWeb || !Platform.isAndroid) return;

    if (!active) {
      await stop();
      return;
    }

    try {
      await _channel.invokeMethod('startOrUpdate', {
        'title': title,
        'body': body,
        'isRunning': isRunning,
        'isCountdown': isCountdown,
        'showSkip': showSkip,
        'targetEndMs': targetEndMs,
        'stopwatchOriginMs': stopwatchOriginMs,
      });
      _isStarted = true;
    } catch (_) {
      // Ignore if running in tests or platform channel unavailable
    }
  }

  @override
  Future<void> stop() async {
    if (kIsWeb || !Platform.isAndroid || !_isStarted) return;
    _isStarted = false;
    try {
      await _channel.invokeMethod('stop');
    } catch (_) {
      // Ignore
    }
  }
}
