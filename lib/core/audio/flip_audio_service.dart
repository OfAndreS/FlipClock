import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import '../models/flipclock_models.dart';
import 'sound_synthesizer.dart';

/// Top-level helper for `compute()` isolate ambient WAV synthesis.
Uint8List _synthesizeAmbientIsolate(int presetIndex) {
  return SoundSynthesizer.generateAmbientWav(AmbientPreset.values[presetIndex]);
}

/// Abstract audio interface so [FlipClockEngine] remains cleanly testable.
abstract class FlipAudioBackend {
  void playFlipTick();
  void playGlassTap({required bool starting});
  void playPhaseComplete();
  void playSubtaskDone();
  void syncAmbient({
    required AmbientPreset preset,
    required bool shouldPlay,
    required double volume,
  });
  void dispose();
}

/// No-op audio backend used in unit/widget tests or when audio is disabled.
class NoopFlipAudioBackend implements FlipAudioBackend {
  const NoopFlipAudioBackend();

  @override
  void playFlipTick() {}

  @override
  void playGlassTap({required bool starting}) {}

  @override
  void playPhaseComplete() {}

  @override
  void playSubtaskDone() {}

  @override
  void syncAmbient({
    required AmbientPreset preset,
    required bool shouldPlay,
    required double volume,
  }) {}

  @override
  void dispose() {}
}

/// Native low-latency audio service powered by SoLoud + miniaudio.
///
/// - Lazily initializes the audio backend only when a sound actually plays.
/// - Synthesizes all SFX & seamless ambient loops in memory (0 bundled audio
///   assets, ~1-3 MB total RAM).
/// - Smoothly fades ambient soundscapes in/out (450ms) and tears down the
///   audio device after inactivity so background CPU stays at ~0%.
class FlipAudioService implements FlipAudioBackend {
  FlipAudioService({this.enabled = true});

  static const _initRetryCooldown = Duration(seconds: 5);

  final bool enabled;
  bool _disposed = false;
  DateTime? _lastInitFailure;
  Future<bool>? _initFuture;

  // Cached WAV bytes (persisted across idle deinit so re-init is instant)
  Uint8List? _flipTickWav;
  Uint8List? _glassTapStartWav;
  Uint8List? _glassTapPauseWav;
  Uint8List? _phaseCompleteWav;
  Uint8List? _subtaskDoneWav;
  final Map<AmbientPreset, Uint8List> _ambientWavCache = {};

  // Loaded SoLoud AudioSources (cleared on deinit)
  AudioSource? _flipTickSource;
  AudioSource? _glassTapStartSource;
  AudioSource? _glassTapPauseSource;
  AudioSource? _phaseCompleteSource;
  AudioSource? _subtaskDoneSource;
  final Map<AmbientPreset, AudioSource> _ambientSources = {};

  // Active ambient playback state
  AmbientPreset _activeAmbientPreset = AmbientPreset.off;
  SoundHandle? _ambientHandle;
  int _ambientRequestId = 0;
  Timer? _ambientStopTimer;
  Timer? _idleDeinitTimer;

  bool get _inInitCooldown =>
      _lastInitFailure != null &&
      DateTime.now().difference(_lastInitFailure!) < _initRetryCooldown;

  Future<bool> _ensureInitialized() async {
    if (!enabled || _disposed || _inInitCooldown) return false;
    if (SoLoud.instance.isInitialized) return true;
    if (_initFuture != null) return _initFuture!;

    _initFuture = () async {
      try {
        await SoLoud.instance.init(
          sampleRate: SoundSynthesizer.sfxSampleRate,
          bufferSize: 2048,
          channels: Channels.stereo,
          lowLatency: true,
        );
        _lastInitFailure = null;
        return true;
      } catch (_) {
        _lastInitFailure = DateTime.now();
        return false;
      } finally {
        _initFuture = null;
      }
    }();
    return _initFuture!;
  }

  void _scheduleIdleDeinit() {
    _idleDeinitTimer?.cancel();
    if (_ambientHandle != null) return;
    _idleDeinitTimer = Timer(const Duration(seconds: 20), () {
      if (_disposed || _ambientHandle != null) return;
      _teardownEngine();
    });
  }

  void _teardownEngine() {
    _idleDeinitTimer?.cancel();
    _idleDeinitTimer = null;
    _ambientStopTimer?.cancel();
    _ambientStopTimer = null;
    _ambientHandle = null;
    _activeAmbientPreset = AmbientPreset.off;
    _flipTickSource = null;
    _glassTapStartSource = null;
    _glassTapPauseSource = null;
    _phaseCompleteSource = null;
    _subtaskDoneSource = null;
    _ambientSources.clear();
    try {
      if (SoLoud.instance.isInitialized) {
        SoLoud.instance.deinit();
      }
    } catch (_) {
      // Ignore shutdown errors
    }
  }

  Future<AudioSource?> _getOrLoadSfx(
    String name,
    AudioSource? Function() getSource,
    void Function(AudioSource) setSource,
    Uint8List Function() getBytes,
  ) async {
    if (!await _ensureInitialized()) return null;
    final existing = getSource();
    if (existing != null) return existing;
    try {
      final src = await SoLoud.instance.loadMem(
        name,
        getBytes(),
        mode: LoadMode.memory,
      );
      if (_disposed || !SoLoud.instance.isInitialized) return null;
      setSource(src);
      return src;
    } catch (_) {
      return null;
    }
  }

  Future<void> _playSfx(
    Future<AudioSource?> Function() loader, {
    double volume = 1.0,
  }) async {
    if (!enabled || _disposed || _inInitCooldown) return;
    final src = await loader();
    if (src == null || _disposed || !SoLoud.instance.isInitialized) return;
    try {
      SoLoud.instance.play(src, volume: volume);
      _scheduleIdleDeinit();
    } catch (_) {
      // Ignore playback errors
    }
  }

  @override
  void playFlipTick() {
    _playSfx(
      () => _getOrLoadSfx(
        'flip_tick.wav',
        () => _flipTickSource,
        (s) => _flipTickSource = s,
        () => _flipTickWav ??= SoundSynthesizer.generateFlipTickWav(),
      ),
    );
  }

  @override
  void playGlassTap({required bool starting}) {
    if (starting) {
      _playSfx(
        () => _getOrLoadSfx(
          'glass_tap_start.wav',
          () => _glassTapStartSource,
          (s) => _glassTapStartSource = s,
          () => _glassTapStartWav ??= SoundSynthesizer.generateGlassTapWav(
            starting: true,
          ),
        ),
      );
    } else {
      _playSfx(
        () => _getOrLoadSfx(
          'glass_tap_pause.wav',
          () => _glassTapPauseSource,
          (s) => _glassTapPauseSource = s,
          () => _glassTapPauseWav ??= SoundSynthesizer.generateGlassTapWav(
            starting: false,
          ),
        ),
      );
    }
  }

  @override
  void playPhaseComplete() {
    _playSfx(
      () => _getOrLoadSfx(
        'phase_complete.wav',
        () => _phaseCompleteSource,
        (s) => _phaseCompleteSource = s,
        () => _phaseCompleteWav ??= SoundSynthesizer.generatePhaseCompleteWav(),
      ),
    );
  }

  @override
  void playSubtaskDone() {
    _playSfx(
      () => _getOrLoadSfx(
        'subtask_done.wav',
        () => _subtaskDoneSource,
        (s) => _subtaskDoneSource = s,
        () => _subtaskDoneWav ??= SoundSynthesizer.generateSubtaskDoneWav(),
      ),
    );
  }

  @override
  void syncAmbient({
    required AmbientPreset preset,
    required bool shouldPlay,
    required double volume,
  }) {
    if (!enabled || _disposed || _inInitCooldown) return;
    final clamped = volume.clamp(0.0, 1.0);
    final wantsSound =
        preset != AmbientPreset.off && shouldPlay && clamped > 0.005;

    final reqId = ++_ambientRequestId;

    if (!wantsSound) {
      _fadeOutAmbient();
      return;
    }

    final targetGain = (clamped * 0.48).clamp(0.001, 1.0);

    // Already playing the same preset: smoothly adjust volume
    if (_ambientHandle != null &&
        _activeAmbientPreset == preset &&
        SoLoud.instance.isInitialized) {
      _ambientStopTimer?.cancel();
      _ambientStopTimer = null;
      _idleDeinitTimer?.cancel();
      try {
        SoLoud.instance.fadeVolume(
          _ambientHandle!,
          targetGain,
          const Duration(milliseconds: 160),
        );
      } catch (_) {
        // Ignore
      }
      return;
    }

    _startAmbientAsync(preset, targetGain, reqId);
  }

  void _fadeOutAmbient() {
    final handle = _ambientHandle;
    if (handle == null) {
      _activeAmbientPreset = AmbientPreset.off;
      _scheduleIdleDeinit();
      return;
    }

    _ambientStopTimer?.cancel();
    _ambientHandle = null;
    _activeAmbientPreset = AmbientPreset.off;

    try {
      if (SoLoud.instance.isInitialized) {
        SoLoud.instance.fadeVolume(
          handle,
          0.0,
          const Duration(milliseconds: 420),
        );
      }
    } catch (_) {
      // Ignore
    }

    _ambientStopTimer = Timer(const Duration(milliseconds: 460), () {
      try {
        if (SoLoud.instance.isInitialized) {
          SoLoud.instance.stop(handle);
        }
      } catch (_) {
        // Ignore
      }
      _scheduleIdleDeinit();
    });
  }

  Future<void> _startAmbientAsync(
    AmbientPreset preset,
    double targetGain,
    int reqId,
  ) async {
    _idleDeinitTimer?.cancel();
    _ambientStopTimer?.cancel();
    _ambientStopTimer = null;
    if (!await _ensureInitialized()) return;
    if (_disposed || reqId != _ambientRequestId) return;

    try {
      var source = _ambientSources[preset];
      if (source == null) {
        final cached = _ambientWavCache[preset];
        final Uint8List wav;
        if (cached != null) {
          wav = cached;
        } else {
          wav = await compute(_synthesizeAmbientIsolate, preset.index);
          if (_disposed) return;
          _ambientWavCache[preset] = wav;
        }
        if (reqId != _ambientRequestId || !SoLoud.instance.isInitialized) {
          return;
        }
        source = await SoLoud.instance.loadMem(
          'ambient_${preset.name}.wav',
          wav,
          mode: LoadMode.memory,
        );
        if (_disposed || !SoLoud.instance.isInitialized) return;
        _ambientSources[preset] = source;
      }

      if (reqId != _ambientRequestId) return;

      // Crossfade out any previous ambient handle
      final oldHandle = _ambientHandle;
      if (oldHandle != null) {
        try {
          SoLoud.instance.fadeVolume(
            oldHandle,
            0.0,
            const Duration(milliseconds: 350),
          );
          Timer(const Duration(milliseconds: 380), () {
            try {
              if (SoLoud.instance.isInitialized) {
                SoLoud.instance.stop(oldHandle);
              }
            } catch (_) {
              // Ignore
            }
          });
        } catch (_) {
          // Ignore
        }
      }

      final handle = SoLoud.instance.play(
        source,
        volume: 0.001,
        looping: true,
      );
      SoLoud.instance.fadeVolume(
        handle,
        targetGain,
        const Duration(milliseconds: 450),
      );
      _ambientHandle = handle;
      _activeAmbientPreset = preset;
    } catch (_) {
      // Ignore playback errors
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _ambientRequestId++;
    _teardownEngine();
  }
}
