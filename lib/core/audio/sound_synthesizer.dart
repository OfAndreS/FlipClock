import 'dart:math' as math;
import 'dart:typed_data';
import '../models/flipclock_models.dart';

/// Pure-Dart procedural PCM-16 WAV synthesizer faithfully matching FlipClock
/// v2.1.0's Web Audio API sound effects (`soundEngine.ts`) and ambient
/// soundscapes (`ambientEngine.ts`).
///
/// Produces standard RIFF/WAVE buffers in memory with zero external asset files
/// and seamless loop crossfading for ambient tracks.
class SoundSynthesizer {
  SoundSynthesizer._();

  static const int sfxSampleRate = 44100;
  static const int ambientSampleRate = 24000;

  /// Subtle mechanical split-flap click (bandpass noise burst + low body thud).
  static Uint8List generateFlipTickWav() {
    const sr = sfxSampleRate;
    const durationSec = 0.032;
    final length = (sr * durationSec).round();
    final samples = Float32List(length);

    final rng = math.Random(4207);
    final bp = _BiquadFilter.bandpass(
      sampleRate: sr.toDouble(),
      frequency: 1650.0,
      q: 1.4,
    );

    final noiseLen = (sr * 0.018).round();
    final thudLen = (sr * 0.026).round();
    double oscPhase = 0.0;

    for (var i = 0; i < length; i++) {
      final t = i / sr;
      double out = 0.0;

      // Filtered noise burst simulating plastic card flap
      if (i < noiseLen) {
        final decay = math.exp((-i / noiseLen) * 6.5);
        final rawNoise = (rng.nextDouble() * 2.0 - 1.0) * decay;
        final filtered = bp.process(rawNoise);
        final env = 0.055 * math.pow(0.001 / 0.055, i / noiseLen);
        out += filtered * env * 3.8;
      }

      // Subtle low triangle body thud (210 Hz -> 85 Hz over 22ms)
      if (i < thudLen) {
        final freqProgress = (t / 0.022).clamp(0.0, 1.0);
        final freq = 210.0 * math.pow(85.0 / 210.0, freqProgress);
        oscPhase += freq / sr;
        final tri = 4.0 * (oscPhase - (oscPhase + 0.5).floor()).abs() - 1.0;
        final gainProgress = (t / 0.024).clamp(0.0, 1.0);
        final env = 0.035 * math.pow(0.001 / 0.035, gainProgress);
        out += tri * env * 2.6;
      }

      samples[i] = out.clamp(-1.0, 1.0);
    }

    return encodeWavPcm16(samples, sampleRate: sr, channels: 1);
  }

  /// Tactile liquid glass tap for start / pause.
  static Uint8List generateGlassTapWav({required bool starting}) {
    const sr = sfxSampleRate;
    const durationSec = 0.095;
    final length = (sr * durationSec).round();
    final samples = Float32List(length);

    final f0 = starting ? 520.0 : 420.0;
    final f1 = starting ? 680.0 : 320.0;
    double phase = 0.0;

    for (var i = 0; i < length; i++) {
      final t = i / sr;
      if (t > 0.085) break;
      final fp = (t / 0.07).clamp(0.0, 1.0);
      final freq = f0 * math.pow(f1 / f0, fp);
      phase += 2.0 * math.pi * freq / sr;

      final gp = (t / 0.08).clamp(0.0, 1.0);
      final attack = (t / 0.004).clamp(0.0, 1.0);
      final env = 0.14 * attack * math.pow(0.0008 / 0.04, gp);
      samples[i] = (math.sin(phase) * env).clamp(-1.0, 1.0);
    }

    return encodeWavPcm16(samples, sampleRate: sr, channels: 1);
  }

  /// Gentle harmonic glass chime when a timer or Pomodoro phase completes.
  static Uint8List generatePhaseCompleteWav() {
    const sr = sfxSampleRate;
    const notes = [523.25, 659.25, 783.99, 1046.5]; // C5, E5, G5, C6
    const durationSec = 1.25;
    final length = (sr * durationSec).round();
    final samples = Float32List(length);

    for (var n = 0; n < notes.length; n++) {
      final freq = notes[n];
      final startSample = (n * 0.13 * sr).round();
      final noteLen = (0.78 * sr).round();

      for (var j = 0; j < noteLen; j++) {
        final idx = startSample + j;
        if (idx >= length) break;
        final t = j / sr;
        double env;
        if (t < 0.02) {
          env = 0.0001 + (0.24 - 0.0001) * (t / 0.02);
        } else {
          final decayProgress = ((t - 0.02) / 0.73).clamp(0.0, 1.0);
          env = 0.24 * math.pow(0.0005 / 0.09, decayProgress);
        }
        final tone = math.sin(2.0 * math.pi * freq * t);
        samples[idx] = (samples[idx] + tone * env).clamp(-1.0, 1.0);
      }
    }

    return encodeWavPcm16(samples, sampleRate: sr, channels: 1);
  }

  /// Crisp positive double-chime for completing a subtask.
  static Uint8List generateSubtaskDoneWav() {
    const sr = sfxSampleRate;
    const notes = [587.33, 880.0];
    const durationSec = 0.48;
    final length = (sr * durationSec).round();
    final samples = Float32List(length);

    for (var n = 0; n < notes.length; n++) {
      final freq = notes[n];
      final startSample = (n * 0.085 * sr).round();
      final noteLen = (0.35 * sr).round();

      for (var j = 0; j < noteLen; j++) {
        final idx = startSample + j;
        if (idx >= length) break;
        final t = j / sr;
        double env;
        if (t < 0.015) {
          env = 0.0001 + (0.18 - 0.0001) * (t / 0.015);
        } else {
          final decayProgress = ((t - 0.015) / 0.305).clamp(0.0, 1.0);
          env = 0.18 * math.pow(0.0005 / 0.065, decayProgress);
        }
        samples[idx] = (samples[idx] + math.sin(2.0 * math.pi * freq * t) * env)
            .clamp(-1.0, 1.0);
      }
    }

    return encodeWavPcm16(samples, sampleRate: sr, channels: 1);
  }

  /// Generates a seamlessly looping stereo WAV for the requested [preset].
  /// Safe to invoke inside `compute()` on a background isolate.
  static Uint8List generateAmbientWav(AmbientPreset preset) {
    switch (preset) {
      case AmbientPreset.off:
        return Uint8List(0);
      case AmbientPreset.brown:
        return _generateBrownWav();
      case AmbientPreset.pink:
        return _generatePinkWav();
      case AmbientPreset.rain:
        return _generateRainWav();
      case AmbientPreset.ocean:
        return _generateOceanWav();
    }
  }

  static Uint8List _generateBrownWav() {
    const sr = ambientSampleRate;
    const seconds = 6;
    final frames = sr * seconds;
    final crossfade = (sr * 0.4).round();
    final total = frames + crossfade;

    final left = Float32List(total);
    final right = Float32List(total);

    for (var ch = 0; ch < 2; ch++) {
      final rng = math.Random(101 + ch * 997);
      final out = ch == 0 ? left : right;
      final lp = _BiquadFilter.lowpass(
        sampleRate: sr.toDouble(),
        frequency: 340.0,
      );
      double lastOut = 0.0;
      for (var i = 0; i < total; i++) {
        final white = rng.nextDouble() * 2.0 - 1.0;
        lastOut = (lastOut + 0.02 * white) / 1.02;
        final brown = (lastOut * 3.1).clamp(-1.0, 1.0);
        out[i] = (lp.process(brown) * 0.92).clamp(-1.0, 1.0);
      }
    }

    return _encodeSeamlessStereo(left, right, frames, crossfade, sr);
  }

  static Uint8List _generatePinkWav() {
    const sr = ambientSampleRate;
    const seconds = 6;
    final frames = sr * seconds;
    final crossfade = (sr * 0.4).round();
    final total = frames + crossfade;

    final left = Float32List(total);
    final right = Float32List(total);

    for (var ch = 0; ch < 2; ch++) {
      final rng = math.Random(202 + ch * 997);
      final out = ch == 0 ? left : right;
      final lp = _BiquadFilter.lowpass(
        sampleRate: sr.toDouble(),
        frequency: 1400.0,
      );
      final pink = _PinkNoiseGen(rng);
      for (var i = 0; i < total; i++) {
        out[i] = (lp.process(pink.next()) * 0.62).clamp(-1.0, 1.0);
      }
    }

    return _encodeSeamlessStereo(left, right, frames, crossfade, sr);
  }

  /// Realistic cozy rain outside a window:
  /// - Warm low roof/window rumble (soft brown noise < 220 Hz)
  /// - Gentle distant rain wash (warmly filtered pink noise, zero harsh TV hiss)
  /// - Hundreds of stochastic 3D-panned raindrop impacts & Minnaert water-bubble
  ///   plinks wrapped seamlessly around a 10-second stereo loop.
  static Uint8List _generateRainWav() {
    const sr = ambientSampleRate;
    const seconds = 10;
    final frames = sr * seconds;
    final crossfade = (sr * 0.5).round();
    final total = frames + crossfade;

    final left = Float32List(total);
    final right = Float32List(total);

    // Layer 1 & 2: Warm rainy ambience + gentle modulated distant wash
    for (var ch = 0; ch < 2; ch++) {
      final rngBrown = math.Random(301 + ch * 997);
      final rngPink = math.Random(307 + ch * 997);
      final out = ch == 0 ? left : right;

      final pink = _PinkNoiseGen(rngPink);
      final washHp = _BiquadFilter.highpass(
        sampleRate: sr.toDouble(),
        frequency: 240.0,
      );
      final washLp = _BiquadFilter.lowpass(
        sampleRate: sr.toDouble(),
        frequency: 1050.0,
        q: 0.65,
      );
      final rumbleLp = _BiquadFilter.lowpass(
        sampleRate: sr.toDouble(),
        frequency: 210.0,
      );

      double brownState = 0.0;
      final stereoPhase = ch == 0 ? 0.0 : 1.35;

      for (var i = 0; i < total; i++) {
        final cycle = 2.0 * math.pi * (i % frames) / frames;
        // Slow organic rain-gust breathing (exact integer cycles over 10s)
        final gust =
            0.84 +
            0.12 * math.sin(cycle + stereoPhase) +
            0.06 * math.sin(2.0 * cycle - stereoPhase * 0.7);

        final whiteB = rngBrown.nextDouble() * 2.0 - 1.0;
        brownState = (brownState + 0.02 * whiteB) / 1.02;
        final rumble = rumbleLp.process((brownState * 3.0).clamp(-1.0, 1.0));

        final wash = washLp.process(washHp.process(pink.next()));

        out[i] = (rumble * 0.24 + wash * 0.44 * gust).clamp(-1.0, 1.0);
      }
    }

    // Layer 3: Stochastic 3D stereo raindrop impacts (pitter-patter & splashes)
    final dropRng = math.Random(31337);
    final dropLeft = Float32List(frames);
    final dropRight = Float32List(frames);

    void addDrop({
      required int startFrame,
      required double pan, // -1 (left) .. +1 (right)
      required double amplitude,
      required double centerFreq,
      required double q,
      required double durationSec,
      required double bubbleMix,
      required double bubbleFreq,
    }) {
      final len = (sr * durationSec).round().clamp(32, sr ~/ 6);
      final bp = _BiquadFilter.bandpass(
        sampleRate: sr.toDouble(),
        frequency: centerFreq,
        q: q,
      );

      // Equal-power stereo panning
      final angle = (pan.clamp(-1.0, 1.0) + 1.0) * 0.25 * math.pi;
      final gainL = math.cos(angle) * amplitude;
      final gainR = math.sin(angle) * amplitude;

      double bubblePhase = 0.0;
      final attackSamples = math.max(4, (sr * 0.0012).round());

      for (var j = 0; j < len; j++) {
        final norm = j / len;
        final attack = j < attackSamples ? (j / attackSamples) : 1.0;
        final env = attack * math.exp(-norm * 6.2);

        // Short filtered water splash transient
        final noiseBurst =
            bp.process(dropRng.nextDouble() * 2.0 - 1.0) * math.exp(-norm * 4.5);

        // Minnaert water-bubble upward pitch chirp
        double bubble = 0.0;
        if (bubbleMix > 0.0) {
          final freq = bubbleFreq * (1.0 + 0.34 * norm);
          bubblePhase += 2.0 * math.pi * freq / sr;
          bubble = math.sin(bubblePhase) * math.exp(-norm * 7.5) * bubbleMix;
        }

        final sample = (noiseBurst * 1.45 + bubble) * env;
        final idx = (startFrame + j) % frames;
        dropLeft[idx] += sample * gainL;
        dropRight[idx] += sample * gainR;
      }
    }

    // 260 soft fine droplets (continuous delicate pitter-patter across stereo field)
    for (var d = 0; d < 260; d++) {
      final u = dropRng.nextDouble();
      addDrop(
        startFrame: dropRng.nextInt(frames),
        pan: dropRng.nextDouble() * 1.8 - 0.9,
        amplitude: 0.05 + 0.14 * (u * u),
        centerFreq: 1300.0 + dropRng.nextDouble() * 2200.0,
        q: 1.8 + dropRng.nextDouble() * 1.6,
        durationSec: 0.007 + dropRng.nextDouble() * 0.011,
        bubbleMix: dropRng.nextDouble() < 0.25 ? 0.14 : 0.0,
        bubbleFreq: 1100.0 + dropRng.nextDouble() * 1400.0,
      );
    }

    // 115 medium foliage / window-ledge drops
    for (var d = 0; d < 115; d++) {
      final u = dropRng.nextDouble();
      addDrop(
        startFrame: dropRng.nextInt(frames),
        pan: dropRng.nextDouble() * 1.7 - 0.85,
        amplitude: 0.08 + 0.20 * (u * u),
        centerFreq: 680.0 + dropRng.nextDouble() * 1150.0,
        q: 1.4 + dropRng.nextDouble() * 1.2,
        durationSec: 0.014 + dropRng.nextDouble() * 0.018,
        bubbleMix: 0.22 + dropRng.nextDouble() * 0.18,
        bubbleFreq: 680.0 + dropRng.nextDouble() * 820.0,
      );
    }

    // 32 closer distinct water droplets with subtle resonant bubble chirp
    for (var d = 0; d < 32; d++) {
      addDrop(
        startFrame: dropRng.nextInt(frames),
        pan: dropRng.nextDouble() * 1.5 - 0.75,
        amplitude: 0.14 + dropRng.nextDouble() * 0.18,
        centerFreq: 480.0 + dropRng.nextDouble() * 620.0,
        q: 1.2 + dropRng.nextDouble() * 0.9,
        durationSec: 0.022 + dropRng.nextDouble() * 0.022,
        bubbleMix: 0.42 + dropRng.nextDouble() * 0.25,
        bubbleFreq: 460.0 + dropRng.nextDouble() * 520.0,
      );
    }

    // Crossfade the continuous ambience bed first, then mix seamlessly-wrapped drops
    // and apply a velvety silk lowpass at 4.6 kHz to eliminate any harsh static.
    final silkL = _BiquadFilter.lowpass(
      sampleRate: sr.toDouble(),
      frequency: 4600.0,
    );
    final silkR = _BiquadFilter.lowpass(
      sampleRate: sr.toDouble(),
      frequency: 4600.0,
    );
    final interleaved = Float32List(frames * 2);

    for (var i = 0; i < frames; i++) {
      double l = left[i];
      double r = right[i];
      if (i < crossfade) {
        final t = i / crossfade;
        final fadeIn = math.sin(t * math.pi * 0.5);
        final fadeOut = math.cos(t * math.pi * 0.5);
        l = l * fadeIn + left[frames + i] * fadeOut;
        r = r * fadeIn + right[frames + i] * fadeOut;
      }
      l = silkL.process(l + dropLeft[i]);
      r = silkR.process(r + dropRight[i]);
      // Gentle soft-clip warmth
      interleaved[i * 2] = (l / (1.0 + l.abs() * 0.18)).clamp(-1.0, 1.0);
      interleaved[i * 2 + 1] = (r / (1.0 + r.abs() * 0.18)).clamp(-1.0, 1.0);
    }

    return encodeWavPcm16(interleaved, sampleRate: sr, channels: 2);
  }

  static Uint8List _generateOceanWav() {
    const sr = ambientSampleRate;
    const seconds = 9; // ~0.11 Hz gentle rolling wave cycle
    final frames = sr * seconds;
    final crossfade = (sr * 0.5).round();
    final total = frames + crossfade;

    final left = Float32List(total);
    final right = Float32List(total);

    for (var ch = 0; ch < 2; ch++) {
      final rng = math.Random(505 + ch * 997);
      final out = ch == 0 ? left : right;
      final lp = _BiquadFilter.lowpass(
        sampleRate: sr.toDouble(),
        frequency: 380.0,
      );
      double lastOut = 0.0;

      for (var i = 0; i < total; i++) {
        final white = rng.nextDouble() * 2.0 - 1.0;
        lastOut = (lastOut + 0.02 * white) / 1.02;
        final brown = (lastOut * 3.1).clamp(-1.0, 1.0);

        // Update filter cutoff every 64 samples for smooth breathing surf
        final cyclePhase = 2.0 * math.pi * (i % frames) / frames;
        final lfo = math.sin(cyclePhase);
        if ((i & 63) == 0) {
          lp.setLowpass(
            sampleRate: sr.toDouble(),
            frequency: (380.0 + 220.0 * lfo).clamp(120.0, 900.0),
          );
        }
        final waveGain = 0.62 + 0.28 * lfo;
        out[i] = (lp.process(brown) * waveGain).clamp(-1.0, 1.0);
      }
    }

    return _encodeSeamlessStereo(left, right, frames, crossfade, sr);
  }

  /// Equal-power crossfades the tail `[frames .. frames + crossfade)` into the
  /// head `[0 .. crossfade)` and encodes an interleaved stereo PCM-16 WAV.
  static Uint8List _encodeSeamlessStereo(
    Float32List left,
    Float32List right,
    int frames,
    int crossfade,
    int sampleRate,
  ) {
    final interleaved = Float32List(frames * 2);

    for (var i = 0; i < frames; i++) {
      double l = left[i];
      double r = right[i];
      if (i < crossfade) {
        final t = i / crossfade;
        final fadeIn = math.sin(t * math.pi * 0.5);
        final fadeOut = math.cos(t * math.pi * 0.5);
        l = l * fadeIn + left[frames + i] * fadeOut;
        r = r * fadeIn + right[frames + i] * fadeOut;
      }
      interleaved[i * 2] = l.clamp(-1.0, 1.0);
      interleaved[i * 2 + 1] = r.clamp(-1.0, 1.0);
    }

    return encodeWavPcm16(interleaved, sampleRate: sampleRate, channels: 2);
  }

  /// Encodes normalized float samples (`-1.0 .. 1.0`) into a RIFF/WAVE PCM-16
  /// byte buffer.
  static Uint8List encodeWavPcm16(
    Float32List samples, {
    required int sampleRate,
    required int channels,
  }) {
    final dataBytes = samples.length * 2;
    final totalBytes = 44 + dataBytes;
    final byteData = ByteData(totalBytes);

    void writeAscii(int offset, String text) {
      for (var i = 0; i < text.length; i++) {
        byteData.setUint8(offset + i, text.codeUnitAt(i));
      }
    }

    final byteRate = sampleRate * channels * 2;
    final blockAlign = channels * 2;

    writeAscii(0, 'RIFF');
    byteData.setUint32(4, 36 + dataBytes, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little); // PCM chunk size
    byteData.setUint16(20, 1, Endian.little); // PCM format
    byteData.setUint16(22, channels, Endian.little);
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, byteRate, Endian.little);
    byteData.setUint16(32, blockAlign, Endian.little);
    byteData.setUint16(34, 16, Endian.little); // bits per sample
    writeAscii(36, 'data');
    byteData.setUint32(40, dataBytes, Endian.little);

    var offset = 44;
    for (var i = 0; i < samples.length; i++) {
      final s = (samples[i].clamp(-1.0, 1.0) * 32767.0).round().clamp(
        -32768,
        32767,
      );
      byteData.setInt16(offset, s, Endian.little);
      offset += 2;
    }

    return byteData.buffer.asUint8List();
  }
}

class _PinkNoiseGen {
  _PinkNoiseGen(this._rng);

  final math.Random _rng;
  double _b0 = 0;
  double _b1 = 0;
  double _b2 = 0;
  double _b3 = 0;
  double _b4 = 0;
  double _b5 = 0;
  double _b6 = 0;

  double next() {
    final white = _rng.nextDouble() * 2.0 - 1.0;
    _b0 = 0.99886 * _b0 + white * 0.0555179;
    _b1 = 0.99332 * _b1 + white * 0.0750759;
    _b2 = 0.96900 * _b2 + white * 0.1538520;
    _b3 = 0.86650 * _b3 + white * 0.3104856;
    _b4 = 0.55000 * _b4 + white * 0.5329522;
    _b5 = -0.7616 * _b5 - white * 0.0168980;
    final out = (_b0 + _b1 + _b2 + _b3 + _b4 + _b5 + _b6 + white * 0.5362) * 0.09;
    _b6 = white * 0.115926;
    return out;
  }
}

/// Standard RBJ Audio EQ Cookbook biquad filter (matches Web Audio API).
class _BiquadFilter {
  _BiquadFilter.lowpass({
    required double sampleRate,
    required double frequency,
    double q = 0.70710678,
  }) {
    setLowpass(sampleRate: sampleRate, frequency: frequency, q: q);
  }

  _BiquadFilter.highpass({
    required double sampleRate,
    required double frequency,
    double q = 0.70710678,
  }) {
    final w0 = 2.0 * math.pi * frequency / sampleRate;
    final cosW0 = math.cos(w0);
    final alpha = math.sin(w0) / (2.0 * q);
    final a0 = 1.0 + alpha;
    _b0 = ((1.0 + cosW0) * 0.5) / a0;
    _b1 = -(1.0 + cosW0) / a0;
    _b2 = ((1.0 + cosW0) * 0.5) / a0;
    _a1 = (-2.0 * cosW0) / a0;
    _a2 = (1.0 - alpha) / a0;
  }

  _BiquadFilter.bandpass({
    required double sampleRate,
    required double frequency,
    required double q,
  }) {
    final w0 = 2.0 * math.pi * frequency / sampleRate;
    final cosW0 = math.cos(w0);
    final alpha = math.sin(w0) / (2.0 * q);
    final a0 = 1.0 + alpha;
    _b0 = alpha / a0;
    _b1 = 0.0;
    _b2 = -alpha / a0;
    _a1 = (-2.0 * cosW0) / a0;
    _a2 = (1.0 - alpha) / a0;
  }

  double _b0 = 1, _b1 = 0, _b2 = 0, _a1 = 0, _a2 = 0;
  double _x1 = 0, _x2 = 0, _y1 = 0, _y2 = 0;

  void setLowpass({
    required double sampleRate,
    required double frequency,
    double q = 0.70710678,
  }) {
    final w0 = 2.0 * math.pi * frequency / sampleRate;
    final cosW0 = math.cos(w0);
    final alpha = math.sin(w0) / (2.0 * q);
    final a0 = 1.0 + alpha;
    _b0 = ((1.0 - cosW0) * 0.5) / a0;
    _b1 = (1.0 - cosW0) / a0;
    _b2 = ((1.0 - cosW0) * 0.5) / a0;
    _a1 = (-2.0 * cosW0) / a0;
    _a2 = (1.0 - alpha) / a0;
  }

  double process(double x) {
    final y = _b0 * x + _b1 * _x1 + _b2 * _x2 - _a1 * _y1 - _a2 * _y2;
    _x2 = _x1;
    _x1 = x;
    _y2 = _y1;
    _y1 = y;
    return y;
  }
}
