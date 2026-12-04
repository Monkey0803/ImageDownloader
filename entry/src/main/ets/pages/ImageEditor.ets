import { DownloadItem } from '../model/Models';
import { AnalysisToken, AssetStamp } from '../model/LibraryAsset';
import { EditDocument, EditRect, EditStroke, ImageEditorPort, PreviewSize } from '../model/ImageEditDocument';
import { ImageEditorWorkflow } from '../service/ImageEditorWorkflow';
import { Control, Font, Palette, Radius, Space } from '../theme/Tokens';
import { SCREEN_INSETS, ScreenMetrics } from '../theme/Metrics';
import { foldState } from '../service/FoldState';
import { SheetStyle } from '../theme/SheetStyle';
import { TransparentGlass } from '../theme/TransparentGlass';
import { HdsColorPicker } from '@kit.UIDesignKit';
import { ImageEditorViewModel } from '../viewmodel/ImageEditorViewModel';
import { ImageEditorCanvas } from '../view/ImageEditorCanvas';
import { AppSheet } from '../view/AppSheet';
import { AppLockVeil } from '../view/AppLockVeil';
import { appLock } from '../service/AppLockService';
import { Glyph } from '../view/Icons';
import { PillButton } from '../view/Widgets';
import { ResponsiveLayout } from '../util/ResponsiveLayout';

interface ImageEditorParams { id?: string; }

class EditorRuntimePort implements ImageEditorPort {
  source: (id: string) => Promise<AssetStamp> = async (id: string): Promise<AssetStamp> => {
    throw new Error('编辑来源尚未就绪');
  };
  info: (stamp: AssetStamp) => Promise<PreviewSize> = async (stamp: AssetStamp): Promise<PreviewSize> => {
    throw new Error('图片尺寸尚未就绪');
  };
  exportAndRegister: (id: string, doc: EditDocument, token: AnalysisToken) => Promise<DownloadItem> =
    async (id: string, doc: EditDocument, token: AnalysisToken): Promise<DownloadItem> => {
      throw new Error('编辑导出尚未就绪');
    };
  showError: (message: string) => void = (message: string): void => {};
  finish: (newId: string) => void = (newId: string): void => {};
}

@ComponentV2
export struct ImageEditor {
  @Require @Param sourceId: string;
  @Event onClose: () => void = (): void => {};
  @Event onBindBack: (handler: () => boolean) => void = (handler: () => boolean): void => {};
  @Local private vm: ImageEditorViewModel = new ImageEditorViewModel();
  @Local private tool: string = 'crop';
  @Local private color: string = '#FF0000';
  @Local private customColor: string = '#FF0000';
  @Local private customSelected: boolean = false;
  @Local private colorDraft: string = '#FF0000';
  @Local private colorPickerOpen: boolean = false;
  @Local private penWidth: number = 4;
  @Local private notice: string = '';
  /** 头部实测高度：悬停态画布要按「折痕上边界 - 头部」算，不能写死。 */
  @Local private headerHeight: number = 0;
  /** 工具区实测高度：普通态画布高度用「视口 - 头部 - 工具区」算，不依赖 layoutWeight。 */
  @Local private toolsHeight: number = 0;
  private leaving: boolean = false;
  /** expandSafeArea only extends drawing; measure the inner Column's real layout viewport. */
  @Local private contentHeight: number = 0;
  @Local private contentTop: number = 0;

  aboutToAppear(): void {
    this.onBindBack((): boolean => this.handleBack());
    const port: EditorRuntimePort = new EditorRuntimePort();
    port.source = (id: string): Promise<AssetStamp> => ImageEditorWorkflow.source(id);
    port.info = (stamp: AssetStamp): Promise<PreviewSize> => ImageEditorWorkflow.info(stamp);
    port.exportAndRegister = (id: string, doc: EditDocument, token: AnalysisToken): Promise<DownloadItem> =>
      ImageEditorWorkflow.exportAndRegister(id, doc, token, this.vm.stamp);
    port.showError = (message: string): void => { this.notice = message; };
    port.finish = (newId: string): void => {
      this.notice = '已保存编辑副本';
      this.leaving = true;
      this.onClose();
    };
    this.vm.attach(port);
    const id: string = this.sourceId;
    this.vm.load(id).catch((error: Error): void => {
      this.notice = '无法打开图片：' + error.message;
    });
  }

  aboutToDisappear(): void { this.onBindBack((): boolean => false); this.vm.cancel(); }

  private exit(): void {
    if (this.leaving) { return; }
    if (this.vm.saving) { this.notice = '正在保存编辑副本，请稍候'; return; }
    if (!this.vm.hasChanges) {
      this.leaving = true; this.vm.cancel(); this.onClose(); return;
    }
    this.getUIContext().showAlertDialog(SheetStyle.confirmation({
      title: '放弃编辑？', message: '当前修改尚未保存。',
      backgroundColor: SheetStyle.background(),
      systemMaterial: SheetStyle.dialogMaterial(),
      primaryButton: { value: '继续编辑', action: (): void => {} },
      secondaryButton: { value: '放弃修改', action: (): void => {
        this.leaving = true; this.vm.cancel(); this.onClose();
      } }
    }));
  }

  handleBack(): boolean {
    if (!appLock.ready || appLock.locked) { return true; }
    if (this.colorPickerOpen) { this.colorPickerOpen = false; return true; }
    this.exit();
    return true;
  }

  @Builder
  private iconAction(glyph: string, label: string, toolKey: string, action: () => void,
    destructive: boolean = false) {
    Button({ type: ButtonType.Normal }) {
      Glyph({ glyph: glyph, glyphSize: 21,
        glyphTone: toolKey.length > 0 && this.tool === toolKey ? Palette.fontOnPrimary :
          (destructive ? Palette.warning : Palette.brand) })
    }
    .layoutWeight(1).height(Control.editorTool).padding(0).borderRadius(Radius.full)
    .backgroundColor(toolKey.length > 0 && this.tool === toolKey ? Palette.primaryButton :
      (destructive ? Palette.dangerBg : Palette.brandFaint))
    .accessibilityText(label).accessibilitySelected(toolKey.length > 0 && this.tool === toolKey)
    .onClick(action)
  }

  @Builder
  private colorButton(value: string, label: string) {
    Button({ type: ButtonType.Circle }) {
      Stack({ alignContent: Alignment.Center }) {
        Circle().width(28).height(28).fill(value)
        if (!this.customSelected && this.color === value) {
          Glyph({ glyph: 'check', glyphSize: 16, glyphTone: Color.White, glyphWeight: 2.2 })
        }
      }.width(36).height(36).borderRadius(18)
        .border({ width: !this.customSelected && this.color === value ? 2 : 0, color: Palette.brand })
    }
    .layoutWeight(1).constraintSize({ minHeight: Control.editorTool }).backgroundColor(Color.Transparent)
    .accessibilityText(label).accessibilitySelected(!this.customSelected && this.color === value)
    .onClick((): void => { this.color = value; this.customSelected = false; })
  }

  private openColorPicker(): void {
    this.colorDraft = this.color;
    this.colorPickerOpen = true;
  }

  private openStrokeWidthPicker(): void {
    const widths: string[] = [];
    for (let value: number = 1; value <= 32; value++) { widths.push(value.toString() + ' px'); }
    this.getUIContext().showTextPickerDialog({
      range: widths,
      selected: this.penWidth - 1,
      canLoop: false,
      backgroundColor: SheetStyle.background(),
      systemMaterial: SheetStyle.dialogMaterial(),
      onAccept: (result: TextPickerResult): void => {
        const index: number = Array.isArray(result.index) ? result.index[0] : result.index;
        if (index >= 0 && index < widths.length) { this.penWidth = index + 1; }
      }
    });
  }

  @Builder
  private colorPickerContent() {
    Column({ space: Space.s12 }) {
      Text('自定义颜色').fontSize(Font.body).fontWeight(FontWeight.Bold).fontColor(TransparentGlass.foreground())
        .width('100%')
      Row({ space: Space.s12 }) {
        HdsColorPicker({ initialColor: this.color,
          onColorSelected: (value: string): void => { this.colorDraft = value; } })
          .width(Control.height).constraintSize({ minHeight: Control.height })
        Text('点按色环选择颜色').fontSize(Font.caption).fontColor(TransparentGlass.secondary())
          .layoutWeight(1)
        Circle().width(28).height(28).fill(this.colorDraft)
          .accessibilityText('待应用颜色')
      }.width('100%').height(48)
      Row({ space: Space.s8 }) {
        Column() {
          PillButton({ label: '取消', small: true, variant: 'tonal', block: true,
            onAction: (): void => { this.colorPickerOpen = false; } })
        }.layoutWeight(1)
        Column() {
          PillButton({ label: '确定', small: true, variant: 'primary', block: true,
            onAction: (): void => {
              this.customColor = this.colorDraft;
              this.color = this.colorDraft;
              this.customSelected = true;
              this.colorPickerOpen = false;
            } })
        }.layoutWeight(1)
      }.width('100%').justifyContent(FlexAlign.SpaceBetween)
    }.width('100%').padding({ left: Space.s16, right: Space.s16, top: Space.s16,
      bottom: SCREEN_INSETS.safeBottom + Space.s16 })
  }

  /** 折痕是一道横带且设备处于悬停态时，画布与工具区按折痕真实边界分区。 */
  private hoverSplit(): boolean {
    return foldState.hoverSplit();
  }

  private windowViewportHeight(): number {
    return foldState.viewportHeight > 0 ? foldState.viewportHeight : ScreenMetrics.height();
  }

  private layoutTop(): number {
    return this.contentHeight > 0 ? this.contentTop : Math.max(SCREEN_INSETS.safeTop, SCREEN_INSETS.captionTop);
  }

  private viewportHeight(): number {
    return this.contentHeight > 0 ? this.contentHeight
      : Math.max(0, this.windowViewportHeight() - this.layoutTop() - SCREEN_INSETS.safeBottom);
  }

  private headerTopPadding(): number {
    return ResponsiveLayout.remainingSafeInset(Math.max(SCREEN_INSETS.safeTop, SCREEN_INSETS.captionTop),
      this.layoutTop()) + Space.s12;
  }

  private toolsBottomPadding(): number {
    return ResponsiveLayout.remainingSafeInset(SCREEN_INSETS.safeBottom,
      this.windowViewportHeight() - this.layoutTop() - this.viewportHeight()) + Space.s8;
  }

  private upperRegionHeight(): number {
    return ResponsiveLayout.contentBoundary(foldState.upperBottom(this.windowViewportHeight()),
      this.layoutTop(), this.viewportHeight());
  }

  private creaseGapHeight(): number {
    const height: number = this.windowViewportHeight();
    const lower: number = ResponsiveLayout.contentBoundary(foldState.lowerTop(height),
      this.layoutTop(), this.viewportHeight());
    // 列间距在两个方向上各占一份，这里扣掉，保证工具区顶边正好落在 lowerTop。
    return Math.max(0, lower - this.upperRegionHeight() - Space.s8 * 2);
  }

  /** 保留原180vp工具区上限，短窗口/悬停态按实测剩余区域收缩，内部仍可滚动。 */
  private toolsMaxHeight(): number {
    const available: number = this.hoverSplit()
      ? this.viewportHeight() - (this.headerHeight + this.canvasHeight() + this.creaseGapHeight() + Space.s8 * 3)
      : this.viewportHeight() - this.headerHeight - Space.s8 * 2;
    return Math.max(0, Math.min(180, available));
  }

  /** 悬停态画布高度：上区边界扣掉头部实测高度与一个列间距。 */
  private canvasHeight(): number {
    return Math.max(0, this.upperRegionHeight() - this.headerHeight - Space.s8);
  }

  /** 普通态画布高度：整页减去头部与工具区，两个列间距也要扣掉。 */
  private canvasFillHeight(): number {
    return Math.max(0, this.viewportHeight() - this.headerHeight - this.toolsHeight - Space.s8 * 2);
  }

  @Builder
  private toolsArea() {
    Scroll() {
      Column({ space: Space.s8 }) {
        Row({ space: Space.s4 }) {
          this.iconAction('crop', '裁剪', 'crop', (): void => { this.tool = 'crop'; })
          this.iconAction('brush', '画笔', 'pen', (): void => { this.tool = 'pen'; })
          this.iconAction('rectangle', '矩形', 'rectangle',
            (): void => { this.tool = 'rectangle'; })
          this.iconAction('rotateLeft', '旋转 90 度', '', (): void => { this.vm.rotate(); })
          this.iconAction('undo', '撤销', '', (): void => { this.vm.undo(); })
          if (this.tool === 'crop') {
            this.iconAction('retry', '重置裁剪', '', (): void => { this.vm.restoreCrop(); })
          } else {
            this.iconAction('trash', '清空标注', '', (): void => { this.vm.clearStrokes(); }, true)
          }        }.width('100%')
        if (this.tool === 'crop') {
          Scroll() {
            Row({ space: Space.s8 }) {
              PillButton({ label: '原比例', small: true, variant: 'tonal',
                onAction: (): void => { this.vm.setAspect(0); } })
              PillButton({ label: '1:1', small: true, variant: 'tonal',
                onAction: (): void => { this.vm.setAspect(1); } })
              PillButton({ label: '4:3', small: true, variant: 'tonal',
                onAction: (): void => { this.vm.setAspect(4 / 3); } })
            }
          }.width('100%').scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
        } else {
          Row({ space: Space.s4 }) {
            this.colorButton('#FF0000', '红色')
            this.colorButton('#0066FF', '蓝色')
            this.colorButton('#000000', '黑色')
            Button({ type: ButtonType.Circle }) {
              Stack({ alignContent: Alignment.Center }) {
                Glyph({ glyph: 'palette', glyphSize: 22, glyphTone: Palette.brand })
                Circle().width(9).height(9).fill(this.customColor)
                  .position({ x: 24, y: 24 })
              }.width(36).height(36).borderRadius(18)
                .border({ width: this.customSelected ? 2 : 0, color: Palette.brand })
            }
            .layoutWeight(1).constraintSize({ minHeight: Control.editorTool }).backgroundColor(Color.Transparent)
            .accessibilityText('自定义颜色').accessibilitySelected(this.customSelected)
            .onClick((): void => { this.openColorPicker(); })
            Button({ type: ButtonType.Normal }) {
              Text(this.penWidth.toString() + ' px').fontSize(Font.aux).fontWeight(FontWeight.Bold)
                .fontColor(Palette.brand)
            }
            .width(72).constraintSize({ minHeight: Control.editorTool }).borderRadius(Radius.r8).backgroundColor(Palette.brandFaint)
            .accessibilityText('线宽 ' + this.penWidth.toString() + ' 像素，打开滚轮选择')
            .onClick((): void => { this.openStrokeWidthPicker(); })
          }.width('100%')
        }
        if (this.notice.length > 0) {
          Text(this.notice).fontSize(Font.caption).fontColor(Palette.fontSecondary)
        }
      }.width('100%').padding({ left: Space.s12, right: Space.s12,
        bottom: this.toolsBottomPadding() })
    }.width('100%').constraintSize({ maxHeight: this.toolsMaxHeight() })
      .onAreaChange((oldValue: Area, newValue: Area): void => {
        this.toolsHeight = Number(newValue.height);
      })
  }

  build() {
    Stack() {
      Column({ space: Space.s8 }) {
        Column({ space: Space.s8 }) {
          if (ResponsiveLayout.stackedDetails(ScreenMetrics.width(), SCREEN_INSETS.fontScale)) {
            Text('编辑图片副本').fontSize(Font.body).lineHeight(Font.bodyLine)
              .fontWeight(FontWeight.Bold).fontColor(Palette.fontPrimary).width('100%')
          }
          Row({ space: Space.s8 }) {
            PillButton({ label: '返回', small: true, variant: 'tonal', onAction: (): void => { this.exit(); } })
            if (ResponsiveLayout.stackedDetails(ScreenMetrics.width(), SCREEN_INSETS.fontScale)) {
              Blank()
            } else {
              Text('编辑图片副本').fontSize(Font.body).lineHeight(Font.bodyLine).maxLines(1)
                .fontWeight(FontWeight.Bold).fontColor(Palette.fontPrimary).layoutWeight(1)
            }
            PillButton({ label: this.vm.saving ? '保存中…' : '保存副本', small: true, variant: 'primary',
              active: this.vm.ready && this.vm.hasChanges && !this.vm.saving,
              onAction: (): void => { this.vm.save(); } })
          }.width('100%')
        }
        .width('100%')
        .padding({ left: Space.s12, right: Space.s12, top: this.headerTopPadding() })
        .onAreaChange((oldValue: Area, newValue: Area): void => {
          this.headerHeight = Number(newValue.height);
        })

        if (this.vm.ready && this.vm.stamp !== undefined) {
          Row() {
            ImageEditorCanvas({ stamp: this.vm.stamp, document: this.vm.document,
              tool: this.tool, color: this.color, strokeWidth: this.penWidth,
              onCrop: (rect: EditRect): void => { this.vm.setCrop(rect); },
              onStroke: (stroke: EditStroke): void => { this.vm.addStroke(stroke); } })
              .width('100%').height('100%')
          }
          .height(this.hoverSplit() ? this.canvasHeight() : this.canvasFillHeight())
          .width('100%').padding({ left: 40, right: 40 })
          if (this.hoverSplit()) {
            // 折痕带整段留白：上区底边界与下区顶边界之间不放任何内容。
            Blank().height(this.creaseGapHeight())
          }
        } else {
          Stack() {
            if (this.vm.loading) { LoadingProgress().width(28).height(28).color(Palette.brand) }
            else { Text(this.notice.length > 0 ? this.notice : '图片不可编辑').fontColor(Palette.fontSecondary) }
          }
          .height(this.hoverSplit() ? this.canvasHeight() : this.canvasFillHeight())
          .width('100%')
          if (this.hoverSplit()) {
            Blank().height(this.creaseGapHeight())
          }
        }

        this.toolsArea()
        AppSheet({ visible: this.colorPickerOpen, initialSize: SheetSize.FIT_CONTENT,
          onDismiss: (): void => { this.colorPickerOpen = false; } }) {
          this.colorPickerContent()
        }
      }
      .width('100%').height('100%').backgroundColor(Palette.bg)
      .onAreaChange((oldValue: Area, newValue: Area): void => {
        const measuredHeight: number = Number(newValue.height);
        const measuredTop: number = Number(newValue.globalPosition.y);
        if (Number.isFinite(measuredHeight) && measuredHeight > 0 && Number.isFinite(measuredTop)) {
          this.contentHeight = measuredHeight;
          this.contentTop = measuredTop;
        }
      })
      if (!appLock.ready || appLock.locked) { AppLockVeil() }
    }
    .width('100%').height('100%').backgroundColor(Palette.bg)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}

/** Compatibility entry for test-only direct launches; the application uses the HDS destination. */
@Entry
@ComponentV2
struct ImageEditorEntry {
  @Local private sourceId: string = '';
  private backHandler: () => boolean = (): boolean => true;

  aboutToAppear(): void {
    const params: ImageEditorParams = this.getUIContext().getRouter().getParams() as ImageEditorParams;
    this.sourceId = params?.id ?? '';
  }

  onBackPress(): boolean { return this.backHandler(); }

  build() {
    Stack() {
      ImageEditor({ sourceId: this.sourceId,
        onBindBack: (handler: () => boolean): void => { this.backHandler = handler; },
        onClose: (): void => { this.getUIContext().getRouter().back(); } })
    }.width('100%').height('100%')
  }
}
