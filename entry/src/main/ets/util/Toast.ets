import { Toast, ToastHandle, ToastPolicy } from '@monkey0803/toast-kit';

/** Keep page-owned prompts from appearing after an asynchronous action outlives the page. */
export class ToastLatch {
  private context: UIContext | undefined = undefined;
  private handle: ToastHandle | undefined = undefined;
  private released: boolean = false;

  bind(context: UIContext): void {
    this.context = context;
  }

  show(text: string): void {
    if (this.released || text.length === 0 || this.context === undefined) {
      return;
    }
    this.handle = Toast.showIn(this.context, text, {
      behavior: { duration: 2600, policy: ToastPolicy.REPLACE }
    });
  }

  release(): void {
    this.released = true;
    this.cancel();
    this.context = undefined;
  }

  cancel(): void {
    if (this.handle !== undefined) {
      this.handle.cancel();
      this.handle = undefined;
    }
  }
}
