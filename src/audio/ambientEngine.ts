import { AmbientPreset } from '../types/app';

class AmbientEngine {
  private ctx: AudioContext | null = null;
  private masterGain: GainNode | null = null;
  private activeNodes: AudioNode[] = [];
  private activeSources: (AudioBufferSourceNode | OscillatorNode)[] = [];
  private currentPreset: AmbientPreset = 'off';
  private isPlaying = false;
  private targetVolume = 0.35;

  private ensureContext(): AudioContext | null {
    if (typeof window === 'undefined') return null;
    if (!this.ctx) {
      const AudioCtx =
        window.AudioContext ||
        (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
      if (!AudioCtx) return null;
      this.ctx = new AudioCtx();
    }
    if (this.ctx.state === 'suspended') {
      this.ctx.resume().catch(() => {});
    }
    return this.ctx;
  }

  private createNoiseBuffer(
    ctx: AudioContext,
    type: 'white' | 'pink' | 'brown',
    seconds = 4
  ): AudioBuffer {
    const length = ctx.sampleRate * seconds;
    const buffer = ctx.createBuffer(2, length, ctx.sampleRate);

    for (let ch = 0; ch < 2; ch++) {
      const output = buffer.getChannelData(ch);

      if (type === 'white') {
        for (let i = 0; i < length; i++) {
          output[i] = Math.random() * 2 - 1;
        }
      } else if (type === 'pink') {
        let b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0;
        for (let i = 0; i < length; i++) {
          const white = Math.random() * 2 - 1;
          b0 = 0.99886 * b0 + white * 0.0555179;
          b1 = 0.99332 * b1 + white * 0.0750759;
          b2 = 0.96900 * b2 + white * 0.1538520;
          b3 = 0.86650 * b3 + white * 0.3104856;
          b4 = 0.55000 * b4 + white * 0.5329522;
          b5 = -0.7616 * b5 - white * 0.0168980;
          output[i] = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.09;
          b6 = white * 0.115926;
        }
      } else {
        // Warm Brownian noise with gentle DC leak prevention
        let lastOut = 0;
        for (let i = 0; i < length; i++) {
          const white = Math.random() * 2 - 1;
          lastOut = (lastOut + 0.02 * white) / 1.02;
          output[i] = Math.max(-1, Math.min(1, lastOut * 3.1));
        }
      }
    }

    return buffer;
  }

  private tearDownGraph(): void {
    for (const src of this.activeSources) {
      try {
        src.stop();
      } catch {
        // already stopped
      }
      try {
        src.disconnect();
      } catch {
        // ignore
      }
    }
    for (const node of this.activeNodes) {
      try {
        node.disconnect();
      } catch {
        // ignore
      }
    }
    this.activeSources = [];
    this.activeNodes = [];
    this.masterGain = null;
    this.isPlaying = false;
  }

  private buildGraph(preset: Exclude<AmbientPreset, 'off'>): void {
    const ctx = this.ensureContext();
    if (!ctx) return;

    this.tearDownGraph();

    const master = ctx.createGain();
    master.gain.setValueAtTime(0.0001, ctx.currentTime);
    master.connect(ctx.destination);
    this.masterGain = master;
    this.activeNodes.push(master);

    if (preset === 'brown') {
      const src = ctx.createBufferSource();
      src.buffer = this.createNoiseBuffer(ctx, 'brown', 5);
      src.loop = true;

      const lowpass = ctx.createBiquadFilter();
      lowpass.type = 'lowpass';
      lowpass.frequency.setValueAtTime(340, ctx.currentTime);

      const trim = ctx.createGain();
      trim.gain.setValueAtTime(0.9, ctx.currentTime);

      src.connect(lowpass);
      lowpass.connect(trim);
      trim.connect(master);
      src.start();

      this.activeSources.push(src);
      this.activeNodes.push(lowpass, trim);
    } else if (preset === 'pink') {
      const src = ctx.createBufferSource();
      src.buffer = this.createNoiseBuffer(ctx, 'pink', 5);
      src.loop = true;

      const lowpass = ctx.createBiquadFilter();
      lowpass.type = 'lowpass';
      lowpass.frequency.setValueAtTime(1400, ctx.currentTime);

      const trim = ctx.createGain();
      trim.gain.setValueAtTime(0.55, ctx.currentTime);

      src.connect(lowpass);
      lowpass.connect(trim);
      trim.connect(master);
      src.start();

      this.activeSources.push(src);
      this.activeNodes.push(lowpass, trim);
    } else if (preset === 'rain') {
      // Layer 1: Soft steady rain bed (filtered pink noise)
      const bed = ctx.createBufferSource();
      bed.buffer = this.createNoiseBuffer(ctx, 'pink', 5);
      bed.loop = true;

      const bedBand = ctx.createBiquadFilter();
      bedBand.type = 'bandpass';
      bedBand.frequency.setValueAtTime(1150, ctx.currentTime);
      bedBand.Q.setValueAtTime(0.55, ctx.currentTime);

      const bedGain = ctx.createGain();
      bedGain.gain.setValueAtTime(0.65, ctx.currentTime);

      bed.connect(bedBand);
      bedBand.connect(bedGain);
      bedGain.connect(master);
      bed.start();

      // Layer 2: Soft high rain shimmer (lightly modulated white noise)
      const shimmer = ctx.createBufferSource();
      shimmer.buffer = this.createNoiseBuffer(ctx, 'white', 4);
      shimmer.loop = true;

      const hiFilter = ctx.createBiquadFilter();
      hiFilter.type = 'bandpass';
      hiFilter.frequency.setValueAtTime(3400, ctx.currentTime);
      hiFilter.Q.setValueAtTime(1.1, ctx.currentTime);

      const shimmerGain = ctx.createGain();
      shimmerGain.gain.setValueAtTime(0.09, ctx.currentTime);

      const lfo = ctx.createOscillator();
      lfo.type = 'sine';
      lfo.frequency.setValueAtTime(0.18, ctx.currentTime);
      const lfoDepth = ctx.createGain();
      lfoDepth.gain.setValueAtTime(0.03, ctx.currentTime);
      lfo.connect(lfoDepth);
      lfoDepth.connect(shimmerGain.gain);

      shimmer.connect(hiFilter);
      hiFilter.connect(shimmerGain);
      shimmerGain.connect(master);
      shimmer.start();
      lfo.start();

      this.activeSources.push(bed, shimmer, lfo);
      this.activeNodes.push(bedBand, bedGain, hiFilter, shimmerGain, lfoDepth);
    } else if (preset === 'ocean') {
      // Gentle rolling surf: brown + pink bed modulated by slow breathing wave LFO
      const src = ctx.createBufferSource();
      src.buffer = this.createNoiseBuffer(ctx, 'brown', 6);
      src.loop = true;

      const filter = ctx.createBiquadFilter();
      filter.type = 'lowpass';
      filter.frequency.setValueAtTime(380, ctx.currentTime);

      const waveGain = ctx.createGain();
      waveGain.gain.setValueAtTime(0.58, ctx.currentTime);

      const lfo = ctx.createOscillator();
      lfo.type = 'sine';
      lfo.frequency.setValueAtTime(0.11, ctx.currentTime); // ~9s gentle wave cycle

      const lfoAmp = ctx.createGain();
      lfoAmp.gain.setValueAtTime(0.28, ctx.currentTime);
      lfo.connect(lfoAmp);
      lfoAmp.connect(waveGain.gain);

      const lfoFreq = ctx.createGain();
      lfoFreq.gain.setValueAtTime(220, ctx.currentTime);
      lfo.connect(lfoFreq);
      lfoFreq.connect(filter.frequency);

      src.connect(filter);
      filter.connect(waveGain);
      waveGain.connect(master);
      src.start();
      lfo.start();

      this.activeSources.push(src, lfo);
      this.activeNodes.push(filter, waveGain, lfoAmp, lfoFreq);
    }

    this.currentPreset = preset;
    this.isPlaying = true;
  }

  /** Smoothly synchronize ambient playback with current settings and timer state */
  sync(preset: AmbientPreset, shouldPlay: boolean, volume: number): void {
    this.targetVolume = Math.max(0, Math.min(1, volume));

    if (preset === 'off' || !shouldPlay || this.targetVolume <= 0.005) {
      if (this.isPlaying && this.ctx && this.masterGain) {
        const now = this.ctx.currentTime;
        this.masterGain.gain.cancelScheduledValues(now);
        this.masterGain.gain.setValueAtTime(Math.max(0.0001, this.masterGain.gain.value), now);
        this.masterGain.gain.exponentialRampToValueAtTime(0.0001, now + 0.45);
        const oldMaster = this.masterGain;
        window.setTimeout(() => {
          if (this.masterGain === oldMaster && !this.isPlaying) {
            this.tearDownGraph();
          }
        }, 500);
        this.isPlaying = false;
      }
      if (preset === 'off') {
        this.currentPreset = 'off';
      }
      return;
    }

    if (!this.isPlaying || this.currentPreset !== preset || !this.masterGain) {
      this.buildGraph(preset);
    }

    if (this.ctx && this.masterGain) {
      const now = this.ctx.currentTime;
      const scaled = Math.max(0.0001, this.targetVolume * 0.42);
      this.masterGain.gain.cancelScheduledValues(now);
      this.masterGain.gain.setValueAtTime(Math.max(0.0001, this.masterGain.gain.value), now);
      this.masterGain.gain.exponentialRampToValueAtTime(scaled, now + 0.45);
    }
  }

  stopImmediate(): void {
    this.tearDownGraph();
    this.currentPreset = 'off';
  }
}

export const ambientEngine = new AmbientEngine();
