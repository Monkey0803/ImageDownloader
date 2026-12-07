import { common } from '@kit.AbilityKit';
import { BatchPreviewRequest } from '../model/BatchPreviewRequest';
import { PreviewOverlayState } from '../model/PreviewOverlayState';
import { ViewerSlide } from '../model/PreviewAsset';
import { BatchPreviewViewModel } from '../viewmodel/BatchPreviewViewModel';
import { PreviewOrientation } from '../service/PreviewOrientation';
import { SystemBars } from '../service/SystemBars';
import { foldState } from '../service/FoldState';
import { PreviewBrowser, PreviewShellState } from './PreviewBrowser';
import { PreviewChrome, PreviewButton } from './PreviewChrome';
import { Thumb } from './Thumb';
import { ZoomablePreviewImage } from './ImageSurface';
import { PictureSelectionButton } from './Widgets';
import { Font, Palette, Radius, Space } from '../theme/Tokens';

/**
 * 批量审核的单组预览：复用 PreviewBrowser 的滑动、缩放、计数与缩略图导航。
 *
 * 批量图片来自网页扫描，预览原图需要带来源组 Referer/Cookie 临时下载；
 * 已下载的图片优先读取本地文件。选择/取消选择直接写回 PictureItem。
 */
@ComponentV2
export struct BatchPreview {
  @Require @Param request: BatchPreviewRequest;
  @Require @Param panels: PreviewOverlayState;
  @Event onClose: () => void = (): void => {};

  @Local private state: BatchPreviewViewModel = new BatchPreviewViewModel();
  private orientation: PreviewOrientation = new PreviewOrientation();
  private foldListener: () => void = (): void => { this.orientation.reapplyOnFoldChange(); };
  private immersiveActive: boolean = false;

  aboutToAppear(): void {
    this.state.open(this.request);
    this.activateImmersion();
  }

  @Monitor('request')
  private onRequestChanged(monitor: IMonitor): void {
    this.state.stop();
    this.panels.reset();
    this.state.open(this.request);
  }

  aboutToDisappear(): void {
    this.state.stop();
    this.deactivateImmersion();
  }

  private activateImmersion(): void {
    if (this.immersiveActive) { return; }
    const context: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.orientation.enter(context);
    foldState.subscribe(this.foldListener);
    SystemBars.enter('batch-preview', context);
    this.immersiveActive = true;
  }

  private deactivateImmersion(): void {
    if (!this.immersiveActive) { return; }
    foldState.unsubscribe(this.foldListener);
    this.orientation.leave();
    SystemBars.leave('batch-preview', this.getUIContext().getHostContext() as common.UIAbilityContext);
    this.immersiveActive = false;
  }

  @Builder
  private slide(slide: ViewerSlide, slideIndex: number, shell: PreviewShellState) {
    if (slideIndex === this.state.index && this.state.uriValue.length > 0) {
      ZoomablePreviewImage({
        imageId: slide.id,
        path: this.state.pathValue,
        fallbackUri: this.state.uriValue,
        readingKey: 'batch:' + slide.sourcePage + ':' + slide.url,
        active: true,
        backgroundMode: shell.backgroundMode,
        controlsVisible: shell.controlsVisible && !this.panels.tools,
        controlsBottom: shell.dockHeight,
        showFitControls: false,
        compactFitControls: true,
        fitCommand: shell.fitCommand,
        allowDismiss: !this.panels.tools && !this.panels.navigation,
        onDismiss: this.onClose,
        onTapImage: (): void => { shell.toggleControls(this.panels); },
        onZoomChange: (value: boolean): void => { shell.zoomed = value; }
      })
        .width('100%').height('100%')
    } else {
      Thumb({ src: slide.src, referer: slide.sourcePage, fit: ImageFit.Contain, fallbackText: '' })
        .width('100%').height('100%')
    }
  }

  @Builder
  private dock(shell: PreviewShellState) {
    Row({ space: Space.s16 }) {
      PictureSelectionButton({
        selected: this.state.selected(),
        diameter: 44,
        unselectedTone: Palette.white,
        onAction: (): void => { this.state.toggleSelected(); }
      })
      Text(this.state.selected() ? '已选入批量' : '选入批量')
        .fontSize(Font.caption)
        .fontColor(Palette.white)
        .onClick((): void => { this.state.toggleSelected(); })
      Blank()
    }
    .width('100%')
    .padding({ top: Space.s12, bottom: Space.s12 })
    .linearGradient(PreviewChrome.bottomGradient())
    .onSizeChange((_oldSize: SizeOptions, newSize: SizeOptions): void => {
      shell.dockHeight = Number(newSize.height);
    })
  }

  @Builder
  private centerOverlay() {
    if (this.state.busy) {
      Column({ space: Space.s8 }) {
        LoadingProgress().width(28).height(28).color(Palette.white)
        Text('正在加载原图…')
          .fontSize(Font.caption)
          .fontColor(Palette.previewSecondary)
      }
      .padding(Space.s16)
      .borderRadius(Radius.r8)
      .backgroundColor('#E6222222')
      .hitTestBehavior(HitTestMode.Default)
    } else if (this.state.uriValue.length === 0 && this.state.message.length > 0) {
      Column({ space: Space.s12 }) {
        Text(this.state.message)
          .fontSize(Font.body)
          .fontColor(Palette.white)
          .textAlign(TextAlign.Center)
        PreviewButton({ label: '重试预览', variant: 'primary',
          onAction: (): void => { this.state.retry(); } })
      }
      .constraintSize({ maxWidth: 340 })
      .padding(Space.s16)
      .borderRadius(Radius.r8)
      .backgroundColor('#E6222222')
      .hitTestBehavior(HitTestMode.Default)
    }
  }

  build() {
    PreviewBrowser({
      panels: this.panels,
      foreground: true,
      slides: this.state.slides,
      index: this.state.index,
      showTitle: true,
      showCounter: true,
      showDetails: false,
      detailsToggle: false,
      showFitInTools: false,
      showBrowseScope: false,
      onIndexChange: (next: number): void => {
        this.panels.navigation = false;
        this.state.moveTo(next);
      },
      onClose: (): void => { this.onClose(); },
      onEdit: (): void => {},
      slideContent: (slide: ViewerSlide, slideIndex: number, shell: PreviewShellState): void => {
        this.slide(slide, slideIndex, shell);
      },
      bottomDock: (shell: PreviewShellState): void => { this.dock(shell); },
      centerOverlay: (): void => { this.centerOverlay(); }
    })
  }
}
