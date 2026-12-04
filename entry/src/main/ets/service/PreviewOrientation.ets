import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

/**
 * Allow rotation only while inspecting images.
 *
 * Preview is the app's deliberate exception to the system rotation lock: use `AUTO_ROTATION`
 * so a landscape photo can fill a landscape screen even when Control Panel rotation is locked.
 * Leaving preview restores the exact preference captured on entry.
 */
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
      await target.setPreferredOrientation(window.Orientation.AUTO_ROTATION);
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
   * 同一折叠状态内只锁一次：折展时先切 `UNSPECIFIED`，让系统按新的窗口比例重新给出姿态，
   * 再把预览页的「不受旋转锁影响的自动旋转」重新挂上。只切
   * `UNSPECIFIED` / `AUTO_ROTATION`，不显式指定横竖屏。
   */
  reapplyOnFoldChange(): void {
    PreviewOrientation.pending = PreviewOrientation.pending.then(async (): Promise<void> => {
      const target: window.Window | undefined = this.target;
      if (target === undefined) { return; }
      await target.setPreferredOrientation(window.Orientation.UNSPECIFIED);
      await new Promise<void>((resolve: () => void): void => { setTimeout(resolve, 0); });
      if (this.target !== target) { return; }
      await target.setPreferredOrientation(window.Orientation.AUTO_ROTATION);
    }).catch((): void => {});
  }
}
