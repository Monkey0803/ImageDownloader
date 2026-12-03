import { Toast, ToastHandle, ToastPolicy } from '@monkey0803/toast-kit';
import { Motion, Space } from '../theme/Tokens';
import { SCREEN_INSETS, ScreenMetrics } from '../theme/Metrics';

/** Keep page-owned prompts from appearing after an asynchronous action outlives the page. */
export class ToastLatch {
  private context: UIContext | undefined = undefined;
  private handle: ToastHandle | undefined = undefined;
  private released: boolean = false;
  private bottom: (() => number) | undefined = undefined;

  bind(context: UIContext, bottom?: () => number): void {
    this.context = context;
    this.bottom = bottom;
  }

  show(text: string): void {
    if (this.released || text.length === 0 || this.context === undefined) {
      return;
    }
    this.handle = Toast.showIn(this.context, text, {
      behavior: { duration: Motion.toast, policy: ToastPolicy.REPLACE,
        bottom: (Math.max(SCREEN_INSETS.keyboardHeight,
          this.bottom !== undefined ? this.bottom() : ScreenMetrics.tabBarSpace(SCREEN_INSETS.safeBottom))
          + Space.s12).toString() + 'vp' }
    });
  }

  release(): void {
    this.released = true;
    this.cancel();
    this.context = undefined;
    this.bottom = undefined;
  }

  cancel(): void {
    if (this.handle !== undefined) {
      this.handle.cancel();
      this.handle = undefined;
    }
  }
}
