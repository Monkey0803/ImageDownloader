/** Shared with the host page so system Back closes the foremost panel first. */
@ObservedV2
export class PreviewOverlayState {
  @Trace ring: boolean = false;
  ringIndex: number = 0;
  @Trace tools: boolean = false;
  @Trace comparison: boolean = false;
  @Trace navigation: boolean = false;

  openRing(index: number): void {
    this.reset();
    this.ringIndex = index;
    this.ring = true;
  }

  closeRing(select: (index: number) => void): boolean {
    if (!this.ring) { return false; }
    this.ring = false;
    select(this.ringIndex);
    return true;
  }

  dismissTop(): boolean {
    if (this.comparison) { this.comparison = false; return true; }
    if (this.tools) { this.tools = false; return true; }
    if (this.navigation) { this.navigation = false; return true; }
    return false;
  }

  reset(): void { this.ring = false; this.tools = false; this.comparison = false; this.navigation = false; }
}
