/** A visible thumbnail waits for a stable viewport before acquiring a playback slot. */
export class ThumbnailMotionLease {
  ready: boolean = false;
  playing: boolean = false;
  cancelled: boolean = false;
  timer: number = -1;
  changed: (playing: boolean) => void = (): void => {};
}

/** Shared by grid/task thumbnails; full-size preview playback is deliberately independent. */
export class ThumbnailMotionBudget {
  private leases: ThumbnailMotionLease[] = [];
  private rotation: number = -1;
  private schedule: (action: () => void, delay: number) => number;
  private unschedule: (id: number) => void;

  constructor(
    schedule: (action: () => void, delay: number) => number =
      (action: () => void, delay: number): number => setTimeout(action, delay),
    unschedule: (id: number) => void = (id: number): void => clearTimeout(id)
  ) { this.schedule = schedule; this.unschedule = unschedule; }

  request(changed: (playing: boolean) => void): ThumbnailMotionLease {
    const lease: ThumbnailMotionLease = new ThumbnailMotionLease();
    lease.changed = changed;
    this.leases.push(lease);
    lease.timer = this.schedule((): void => {
      lease.timer = -1;
      if (lease.cancelled) { return; }
      lease.ready = true;
      this.rebalance();
    }, 350);
    return lease;
  }

  release(lease: ThumbnailMotionLease): void {
    if (lease.cancelled) { return; }
    lease.cancelled = true;
    if (lease.timer >= 0) { this.unschedule(lease.timer); lease.timer = -1; }
    this.leases = this.leases.filter((entry: ThumbnailMotionLease): boolean => entry !== lease);
    this.setPlaying(lease, false);
    this.rebalance();
  }

  private setPlaying(lease: ThumbnailMotionLease, playing: boolean): void {
    if (lease.playing === playing) { return; }
    lease.playing = playing;
    lease.changed(playing);
  }

  private rebalance(): void {
    let active: number = this.leases.filter((entry: ThumbnailMotionLease): boolean => entry.playing).length;
    for (const lease of this.leases) {
      if (active >= 2) { break; }
      if (lease.ready && !lease.playing) { this.setPlaying(lease, true); active++; }
    }
    const ready: number = this.leases.filter((entry: ThumbnailMotionLease): boolean => entry.ready).length;
    if (ready <= 2) {
      if (this.rotation >= 0) { this.unschedule(this.rotation); this.rotation = -1; }
    } else if (this.rotation < 0) {
      this.rotation = this.schedule((): void => {
        this.rotation = -1;
        const previous: ThumbnailMotionLease[] = this.leases.filter(
          (entry: ThumbnailMotionLease): boolean => entry.playing);
        this.leases = this.leases.filter((entry: ThumbnailMotionLease): boolean => !entry.playing).concat(previous);
        // Revoke the previous pair before granting the next pair; Thumb removes their native nodes.
        for (const lease of previous) { this.setPlaying(lease, false); }
        this.rebalance();
      }, 4000);
    }
  }
}

export const THUMBNAIL_MOTION: ThumbnailMotionBudget = new ThumbnailMotionBudget();
