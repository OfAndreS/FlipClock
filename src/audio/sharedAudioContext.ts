/**
 * Shared single AudioContext across SoundEngine and AmbientEngine.
 * Automatically suspends after a short idle period when no ambient sound
 * or one-shot sound effect is playing, freeing Chromium's AudioService thread.
 */
class SharedAudioHost {
  private ctx: AudioContext | null = null;
  private ambientActive = false;
  private suspendTimer: number | null = null;

  getContext(): AudioContext | null {
    if (typeof window === 'undefined') return null;
    if (!this.ctx) {
      const AudioCtx =
        window.AudioContext ||
        (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
      if (!AudioCtx) return null;
      this.ctx = new AudioCtx();
    }
    this.clearSuspendTimer();
    if (this.ctx.state === 'suspended') {
      this.ctx.resume().catch(() => {});
    }
    return this.ctx;
  }

  setAmbientActive(active: boolean): void {
    this.ambientActive = active;
    if (active) {
      this.clearSuspendTimer();
    } else {
      this.scheduleSuspendIfIdle(1200);
    }
  }

  scheduleSuspendIfIdle(delayMs = 1200): void {
    if (this.ambientActive || !this.ctx) return;
    this.clearSuspendTimer();
    this.suspendTimer = window.setTimeout(() => {
      this.suspendTimer = null;
      if (!this.ambientActive && this.ctx && this.ctx.state === 'running') {
        this.ctx.suspend().catch(() => {});
      }
    }, delayMs);
  }

  private clearSuspendTimer(): void {
    if (this.suspendTimer !== null) {
      window.clearTimeout(this.suspendTimer);
      this.suspendTimer = null;
    }
  }
}

export const sharedAudioHost = new SharedAudioHost();
