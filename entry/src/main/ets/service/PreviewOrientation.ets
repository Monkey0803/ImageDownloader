import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

/** Allow rotation only while inspecting images, respecting the user's rotation lock. */
export class PreviewOrientation {
  private static pending: Promise<void> = Promise.resolve();
  private target: window.Window | undefined = undefined;
  private previous: window.Orientation = window.Orientation.UNSPECIFIED;

  enter(context: common.UIAbilityContext): void {
    PreviewOrientation.pending = PreviewOrientation.pending.then(async (): Promise<void> => {
      if (this.target !== undefined) { return; }
      const target: window.Window = await window.getLastWindow(context);
      this.previous = target.getPreferredOrientation();
      this.target = target;
      await target.setPreferredOrientation(window.Orientation.AUTO_ROTATION_RESTRICTED);
    }).catch((): void => {});
  }

  leave(): void {
    PreviewOrientation.pending = PreviewOrientation.pending.then(async (): Promise<void> => {
      const target: window.Window | undefined = this.target;
      this.target = undefined;
      if (target !== undefined) { await target.setPreferredOrientation(this.previous); }
    }).catch((): void => {});
  }

  /**
   * 折展后重新选一次方向。
   *
   * 同一折叠状态内只锁一次：折展时先解锁，让系统按新的窗口比例给方向，再把预览页的
   * 「允许跟随系统旋转」重新挂上。只切 `UNSPECIFIED` / `AUTO_ROTATION_RESTRICTED`，
   * 不显式指定横竖屏，用户开着旋转锁时行为不变。
   */
  reapplyOnFoldChange(): void {
    PreviewOrientation.pending = PreviewOrientation.pending.then(async (): Promise<void> => {
      const target: window.Window | undefined = this.target;
      if (target === undefined) { return; }
      await target.setPreferredOrientation(window.Orientation.UNSPECIFIED);
      await new Promise<void>((resolve: () => void): void => { setTimeout(resolve, 0); });
      if (this.target !== target) { return; }
      await target.setPreferredOrientation(window.Orientation.AUTO_ROTATION_RESTRICTED);
    }).catch((): void => {});
  }
}
