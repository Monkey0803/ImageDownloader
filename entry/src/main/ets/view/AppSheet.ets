import { SheetStyle } from '../theme/SheetStyle';
import { DownloadStore } from '../service/DownloadStore';
import { ScreenMetrics } from '../theme/Metrics';
import { Control } from '../theme/Tokens';
import { ResponsiveLayout } from '../util/ResponsiveLayout';

/**
 * 统一的半模态宿主。放在页面 Stack 内，与页面内容同级。
 *
 * 根节点是 `height('100%')` 的**宿主层**（只是 bindSheet 的挂载点）。它必须放在满屏容器里；
 * 放进自动高度的容器（例如底部选择条那条 Row 的 Stack）时，百分比会回退到父容器的可用空间，
 * 把外层一起撑成全屏 → 兄弟内容被居中、并且整层吃掉触摸（见 AGENT.md 坑 23）。
 * 非满屏场景请用 `.width(0).height(0)` 的宿主把它从布局里摘出来。
 */
@ComponentV2
export struct AppSheet {
  @Param visible: boolean = false;
  @Param initialSize: SheetSize | Length = SheetSize.MEDIUM;
  @Param detents: [SheetSize | Length, SheetSize | Length, SheetSize | Length] | undefined = undefined;
  @Param showClose: boolean = false;
  @Param dragBar: boolean = true;
  @Param useMaterial: boolean = true;
  @Param keyboardAvoidMode: SheetKeyboardAvoidMode = SheetKeyboardAvoidMode.RESIZE_ONLY;
  @Param opaqueBackground: boolean = false;
  @Param scrollSizeMode: ScrollSizeMode | undefined = undefined;
  @Event onDismiss: () => void = (): void => {};
  @Event onShown: () => void = (): void => {};
  @Event onWillDismiss: (action: DismissSheetAction) => void = (action: DismissSheetAction): void => {
    action.dismiss();
  };

  @Builder
  emptyContent() {}

  @BuilderParam content: () => void = this.emptyContent;

  @Builder
  private sheetContent() {
    this.content()
  }

  private sheetDetents(): [SheetSize | Length, SheetSize | Length, SheetSize | Length] {
    const maximum: number = ScreenMetrics.sheetHeight();
    if (this.detents !== undefined) {
      return [this.boundedHeight(this.detents[0], maximum),
        this.boundedHeight(this.detents[1], maximum), this.boundedHeight(this.detents[2], maximum)];
    }
    return [this.boundedHeight(this.initialSize, maximum), maximum, Math.min(320, maximum)];
  }

  private boundedHeight(size: SheetSize | Length, maximum: number): SheetSize | Length {
    if (size === SheetSize.FIT_CONTENT) { return SheetSize.FIT_CONTENT; }
    if (size === SheetSize.LARGE) { return maximum; }
    if (size === SheetSize.MEDIUM) { return Math.min(ScreenMetrics.height() * 0.6, maximum); }
    if (typeof size === 'number') { return Math.min(size, maximum); }
    // Existing callers use numeric vp or SheetSize. Unknown lengths safely use the bounded maximum.
    return maximum;
  }

  private options(): SheetOptions {
    const immersiveOn: boolean = this.useMaterial && DownloadStore.lightEffect
      && DownloadStore.materialType !== 'none';
    const material: SystemUiMaterial | undefined = SheetStyle.material(immersiveOn);
    return {
      detents: this.sheetDetents(),
      preferType: ResponsiveLayout.centeredSheet(ScreenMetrics.width()) ? SheetType.CENTER : SheetType.BOTTOM,
      width: ScreenMetrics.width() >= Control.sheetBreakpoint ? ScreenMetrics.overlayWidth() : undefined,
      keyboardAvoidMode: this.keyboardAvoidMode,
      dragBar: this.dragBar,
      showClose: this.showClose,
      scrollSizeMode: this.scrollSizeMode,
      backgroundColor: SheetStyle.sheetBackground(material, immersiveOn, this.opaqueBackground),
      systemMaterial: material,
      onWillDismiss: (action: DismissSheetAction): void => { this.onWillDismiss(action); },
      onAppear: (): void => { this.onShown(); },
      onDisappear: (): void => { this.onDismiss(); }
    };
  }

  build() {
    Stack()
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.None)
      .bindSheet(this.visible, this.sheetContent(), this.options())
  }
}
