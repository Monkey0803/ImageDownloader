import { accessibility } from '@kit.AccessibilityKit';

/** Ability-owned accessibility preference; media autoplay retains its separate user setting. */
@ObservedV2
export class UiMotionController {
  @Trace reduced: boolean = false;
  private attached: boolean = false;

  refresh(): void {
    try { this.reduced = accessibility.isAnimationReduceEnabledSync(); }
    catch (error) { /* Keep the last known preference when the service is unavailable. */ }
  }

  attach(): void {
    this.refresh();
    if (this.attached) { return; }
    try {
      accessibility.onAnimationReduceStateChange(onUiAnimationReduceChange);
      this.attached = true;
    } catch (error) { /* Foreground refresh remains available without subscription. */ }
  }

  detach(): void {
    if (!this.attached) { return; }
    try { accessibility.offAnimationReduceStateChange(onUiAnimationReduceChange); }
    catch (error) { /* The Ability is leaving; do not retain a local subscription flag. */ }
    this.attached = false;
  }

  duration(normal: number): number {
    return this.reduced ? 0 : normal;
  }
}

function onUiAnimationReduceChange(enabled: boolean): void {
  uiMotion.reduced = enabled;
}

export const uiMotion: UiMotionController = new UiMotionController();
