import { common } from '@kit.AbilityKit';
import { display, window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { FoldGeometry, FoldRect, FoldRegion, FoldSplit } from '../util/FoldGeometry';

const TAG: string = 'FoldState';

/**
 * 折展状态的唯一入口。
 *
 * 页面只读 `@Trace` 字段，不自己调 `display.*`：折痕坐标要换单位、要判断方向、要在
 * 非折叠机上安全降级，这些事分散到各页面必然走样。装配与回收见 `EntryAbility`。
 *
 * **布局只信窗口尺寸，折展状态只用来选悬停分支**（官方「开合连续性」结论）：
 * `windowSizeChange` 驱动断点与重排，`foldStatus` 只决定要不要上下分区。
 */
@ObservedV2
export class FoldState {
  /** 'unknown' | 'folded' | 'expanded' | 'halfFolded'。 */
  @Trace status: string = 'unknown';
  /** 'unknown' | 'full' | 'main' | 'sub' | 'coordination'。 */
  @Trace displayMode: string = 'unknown';
  @Trace halfFolded: boolean = false;
  @Trace creaseKnown: boolean = false;
  @Trace creaseVertical: boolean = false;
  @Trace creaseLeft: number = 0;
  @Trace creaseTop: number = 0;
  @Trace creaseWidth: number = 0;
  @Trace creaseHeight: number = 0;
  /** 当前窗口可视尺寸（vp），随 windowSizeChange 更新。 */
  @Trace viewportWidth: number = 0;
  @Trace viewportHeight: number = 0;

  private attached: boolean = false;
  private attachRequest: number = 0;
  private ui: UIContext | undefined = undefined;
  private target: window.Window | undefined = undefined;
  /** 折展事件订阅者（窗口尺寸变化不通知，避免折展动画里反复重选方向）。 */
  private listeners: Set<() => void> = new Set<() => void>();

  subscribe(listener: () => void): void { this.listeners.add(listener); }
  unsubscribe(listener: () => void): void { this.listeners.delete(listener); }

  /** 折痕是一道横带：编辑页、预览页按它做上下分区。 */
  horizontalCrease(): boolean {
    return this.creaseKnown && !this.creaseVertical;
  }

  /** 悬停态且折痕不是竖向，才进入「上展示下操作」；没有折痕数据时按 50% 中线回退。 */
  hoverSplit(): boolean {
    return this.halfFolded && !this.creaseVertical;
  }

  /** 上分区内容底边界；`fallback` 用于窗口尺寸还没读到时。 */
  upperBottom(fallback: number = 0): number {
    return this.split(fallback).upperBottom;
  }

  /** 下分区内容顶边界。 */
  lowerTop(fallback: number = 0): number {
    return this.split(fallback).lowerTop;
  }

  /** 上分区控件与折痕之间的安全间距。 */
  upperGuard(): number {
    return this.halfFolded ? FoldGeometry.UPPER_GAP : 0;
  }

  /** 下分区控件与折痕之间的安全间距。 */
  lowerGuard(): number {
    return this.halfFolded ? FoldGeometry.LOWER_GAP : 0;
  }

  async attach(context: common.UIAbilityContext): Promise<void> {
    this.detach();
    const request: number = ++this.attachRequest;
    try {
      const target: window.Window = await window.getLastWindow(context);
      // 异步等窗口期间 Ability 可能已经销毁：晚到的窗口不能再挂监听。
      if (request !== this.attachRequest) { return; }
      this.target = target;
      this.ui = target.getUIContext();
      target.on('windowSizeChange', this.onWindowSize);
    } catch (error) {
      hilog.error(0x0000, TAG, 'window attach failed: %{public}s', JSON.stringify(error));
    }
    try {
      display.on('foldStatusChange', this.onFoldStatus);
      display.on('foldDisplayModeChange', this.onDisplayMode);
    } catch (error) {
      // 非折叠机或低版本没有折展事件：保持 unknown，页面走原有分支。
      hilog.info(0x0000, TAG, 'fold listeners unavailable: %{public}s', JSON.stringify(error));
    }
    if (request !== this.attachRequest) { return; }
    this.attached = true;
    this.refresh();
  }

  detach(): void {
    this.attachRequest++;
    if (this.target !== undefined) {
      try { this.target.off('windowSizeChange', this.onWindowSize); } catch (error) {}
      this.target = undefined;
    }
    this.ui = undefined;
    try { display.off('foldStatusChange', this.onFoldStatus); } catch (error) {}
    try { display.off('foldDisplayModeChange', this.onDisplayMode); } catch (error) {}
    this.attached = false;
    this.creaseKnown = false;
    this.creaseVertical = false;
    this.creaseLeft = 0;
    this.creaseTop = 0;
    this.creaseWidth = 0;
    this.creaseHeight = 0;
    this.viewportWidth = 0;
    this.viewportHeight = 0;
    this.halfFolded = false;
  }

  refresh(): void {
    try {
      this.status = FoldState.statusName(display.getFoldStatus());
      this.displayMode = FoldState.modeName(display.getFoldDisplayMode());
    } catch (error) {
      this.status = 'unknown';
      this.displayMode = 'unknown';
    }
    this.halfFolded = this.status === 'halfFolded';
    this.readViewport();
    this.readCrease();
    this.emit();
  }

  private onWindowSize: (size: window.Size) => void = (size: window.Size): void => {
    this.viewportWidth = this.vp(size.width);
    this.viewportHeight = this.vp(size.height);
    this.readCrease();
  };

  private onFoldStatus: (status: display.FoldStatus) => void = (status: display.FoldStatus): void => {
    this.status = FoldState.statusName(status);
    this.halfFolded = this.status === 'halfFolded';
    this.readViewport();
    this.readCrease();
    this.notifyFold();
  };

  private onDisplayMode: (mode: display.FoldDisplayMode) => void = (mode: display.FoldDisplayMode): void => {
    this.displayMode = FoldState.modeName(mode);
    this.readCrease();
    this.notifyFold();
  };

  /** 窗口尺寸优先；还没拿到窗口时退回屏幕尺寸，保证首帧也有可用分区。 */
  private readViewport(): void {
    if (this.target !== undefined) {
      try {
        const rect: window.Rect = this.target.getWindowProperties().windowRect;
        if (rect.width > 0 && rect.height > 0) {
          this.viewportWidth = this.vp(rect.width);
          this.viewportHeight = this.vp(rect.height);
          return;
        }
      } catch (error) {
      }
    }
    if (this.viewportWidth > 0 && this.viewportHeight > 0) { return; }
    try {
      const info: display.Display = display.getDefaultDisplaySync();
      this.viewportWidth = this.vp(info.width);
      this.viewportHeight = this.vp(info.height);
    } catch (error) {
    }
  }

  private readCrease(): void {
    let region: FoldRegion = new FoldRegion();
    try {
      if (display.isFoldable()) {
        const crease: display.FoldCreaseRegion = display.getCurrentFoldCreaseRegion();
        const rects: display.Rect[] = crease.creaseRects;
        if (rects.length > 0) {
          const rect: display.Rect = rects[0];
          // 折痕是屏幕全局坐标：窗口不是全屏（分屏/悬浮窗）时先减去窗口原点，避免避让区整体偏移。
          let windowLeft: number = 0;
          let windowTop: number = 0;
          if (this.target !== undefined) {
            try {
              const windowRect: window.Rect = this.target.getWindowProperties().windowRect;
              windowLeft = windowRect.left;
              windowTop = windowRect.top;
            } catch (error) {
            }
          }
          const mapped: FoldRect = new FoldRect();
          mapped.left = this.vp(rect.left - windowLeft);
          mapped.top = this.vp(rect.top - windowTop);
          mapped.width = this.vp(rect.width);
          mapped.height = this.vp(rect.height);
          region = FoldGeometry.region(mapped, this.viewportWidth, this.viewportHeight);
        }
      }
    } catch (error) {
      // 非折叠机没有折痕：保持 known=false，由上层按 50% 中线回退。
    }
    this.creaseKnown = region.known;
    this.creaseVertical = region.vertical;
    this.creaseLeft = region.left;
    this.creaseTop = region.top;
    this.creaseWidth = region.width;
    this.creaseHeight = region.height;
  }

  private split(fallback: number): FoldSplit {
    const height: number = this.viewportHeight > 0 ? this.viewportHeight : fallback;
    const region: FoldRegion = new FoldRegion();
    region.known = this.creaseKnown;
    region.vertical = this.creaseVertical;
    region.horizontal = this.creaseKnown && !this.creaseVertical;
    region.top = this.creaseTop;
    region.height = this.creaseHeight;
    return FoldGeometry.split(region, height);
  }

  private vp(px: number): number {
    const ui: UIContext | undefined = this.ui;
    if (ui !== undefined) {
      try { return ui.px2vp(px); } catch (error) {}
    }
    try {
      const density: number = display.getDefaultDisplaySync().densityPixels;
      return density > 0 ? px / density : px;
    } catch (error) {
      return px;
    }
  }

  private emit(): void {
    if (!this.attached) { return; }
    for (const listener of this.listeners) {
      try { listener(); } catch (error) {}
    }
  }

  /** 只有折展/显示模式变化才通知订阅者；窗口尺寸变化不触发。 */
  private notifyFold(): void {
    this.emit();
  }

  private static statusName(status: display.FoldStatus): string {
    if (status === display.FoldStatus.FOLD_STATUS_EXPANDED
      || status === display.FoldStatus.FOLD_STATUS_EXPANDED_WITH_SECOND_EXPANDED) {
      return 'expanded';
    }
    if (status === display.FoldStatus.FOLD_STATUS_FOLDED
      || status === display.FoldStatus.FOLD_STATUS_FOLDED_WITH_SECOND_EXPANDED) {
      return 'folded';
    }
    if (status === display.FoldStatus.FOLD_STATUS_HALF_FOLDED
      || status === display.FoldStatus.FOLD_STATUS_HALF_FOLDED_WITH_SECOND_EXPANDED
      || status === display.FoldStatus.FOLD_STATUS_EXPANDED_WITH_SECOND_HALF_FOLDED
      || status === display.FoldStatus.FOLD_STATUS_HALF_FOLDED_WITH_SECOND_HALF_FOLDED
      || status === display.FoldStatus.FOLD_STATUS_FOLDED_WITH_SECOND_HALF_FOLDED) {
      return 'halfFolded';
    }
    return 'unknown';
  }

  private static modeName(mode: display.FoldDisplayMode): string {
    if (mode === display.FoldDisplayMode.FOLD_DISPLAY_MODE_FULL) { return 'full'; }
    if (mode === display.FoldDisplayMode.FOLD_DISPLAY_MODE_MAIN) { return 'main'; }
    if (mode === display.FoldDisplayMode.FOLD_DISPLAY_MODE_SUB) { return 'sub'; }
    if (mode === display.FoldDisplayMode.FOLD_DISPLAY_MODE_COORDINATION) { return 'coordination'; }
    return 'unknown';
  }
}

export const foldState: FoldState = new FoldState();
