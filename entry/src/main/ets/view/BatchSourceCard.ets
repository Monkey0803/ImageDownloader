import { LengthMetrics } from '@kit.ArkUI';
import { BatchPageGroup } from '../service/BatchPageGroups';
import { PictureItem } from '../model/Models';
import { Thumb } from './Thumb';
import { Glyph } from './Icons';
import { PictureSelectionButton, PillButton } from './Widgets';
import { Control, Font, Motion, Palette, Radius, Space } from '../theme/Tokens';
import { ResponsiveLayout } from '../util/ResponsiveLayout';
import { uiMotion } from '../service/UiMotionController';

/**
 * 批量审核里的单个图片格。
 *
 * 选择边框用固定尺寸的 overlay 绘制，不参与布局；选择态只影响边框颜色和选择按钮，
 * 不把 selected 传给 Thumb，避免切换选中时缩略图重新布局或重载。
 */
@ComponentV2
struct BatchImageTile {
  @Require @Param picture: PictureItem;
  @Param referer: string = '';
  @Param tileSize: number = 72;
  @Param selectionId: string = '';
  @Event onPreview: (picture: PictureItem) => void = (picture: PictureItem): void => {};
  @Event onToggle: (uid: string) => void = (uid: string): void => {};

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Thumb({
        src: this.picture.url,
        referer: this.referer,
        fallbackText: this.picture.kind === 'livephoto' ? '实况照片包' : '预览失败，可尝试下载'
      })
        .width(this.tileSize).height(this.tileSize)
        .borderRadius(Radius.r6).clip(true)
        .onClick((): void => { this.onPreview(this.picture); })
        .accessibilityText('预览图片 ' + this.picture.name)
      Row()
        .width('100%').height('100%')
        .borderWidth(2)
        .borderColor(this.picture.selected ? Palette.brand : Color.Transparent)
        .borderRadius(Radius.r6)
        .hitTestBehavior(HitTestMode.None)
      PictureSelectionButton({
        selected: this.picture.selected,
        diameter: 32,
        onAction: (): void => { this.onToggle(this.picture.uid); }
      })
        .id(this.selectionId)
        .margin({ right: 2, bottom: 2 })
    }
    .width(this.tileSize)
    .height(this.tileSize)
  }
}

/**
 * 批量审核里的一个来源卡片。
 *
 * 图片默认只显示两行，展开后才渲染整组；`expanded` 是纯展示状态，不写回业务模型。
 * 网格用固定格子尺寸 + Flex 换行，避免横向 List 与纵向 List 嵌套滚动。
 */
@ComponentV2
export struct BatchSourceCard {
  @Require @Param group: BatchPageGroup;
  /** 页面内容区的实际可用宽度（未扣卡片内边距）。 */
  @Param contentWidth: number = 0;
  @Param busy: boolean = false;
  @Local private expanded: boolean = false;
  @Event onToggle: (groupId: string, uid: string) => void =
    (groupId: string, uid: string): void => {};
  @Event onSelectAll: (group: BatchPageGroup) => void =
    (group: BatchPageGroup): void => {};
  @Event onPreview: (pictures: PictureItem[], startId: string, referer: string) => void =
    (pictures: PictureItem[], startId: string, referer: string): void => {};
  @Event onRetry: (group: BatchPageGroup) => void =
    (group: BatchPageGroup): void => {};
  @Event onOpenPage: (group: BatchPageGroup) => void =
    (group: BatchPageGroup): void => {};
  @Event onImportDirect: (group: BatchPageGroup) => void =
    (group: BatchPageGroup): void => {};

  private columns(): number {
    return ResponsiveLayout.batchColumns(this.contentWidth);
  }

  private cellSize(): number {
    const inner: number = this.contentWidth - Space.s12 * 2;
    const gap: number = Space.s6 * (this.columns() - 1);
    return Math.max(56, Math.floor((inner - gap) / this.columns()));
  }

  private collapsedLimit(): number {
    return this.columns() * 2;
  }

  private visiblePictures(): PictureItem[] {
    return this.expanded ? this.group.pictures : this.group.pictures.slice(0, this.collapsedLimit());
  }

  private allSelected(): boolean {
    return this.group.pictures.length > 0
      && this.group.pictures.every((picture: PictureItem): boolean => picture.selected);
  }

  private refererOf(picture: PictureItem): string {
    return this.group.kind === 'direct' ? picture.url : this.group.pageUrl;
  }

  private statusText(): string {
    if (this.group.status === 'loading') { return '正在解析网页…'; }
    if (this.group.status === 'waiting') { return '等待解析'; }
    if (this.group.status === 'failed') {
      return this.group.message.length > 0 ? this.group.message : '解析失败，可重试';
    }
    return '';
  }

  private statusTone(): ResourceColor {
    if (this.group.status === 'failed') { return Palette.warning; }
    if (this.group.status === 'loading') { return Palette.brand; }
    if (this.group.status === 'waiting') { return Palette.fontTertiary; }
    return Palette.fontSecondary;
  }

  private toggleExpanded(): void {
    this.getUIContext().animateTo({ duration: uiMotion.duration(Motion.normal), curve: Curve.EaseOut }, (): void => {
      this.expanded = !this.expanded;
    });
  }

  @Builder
  private groupActions() {
    Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(Space.s8), cross: LengthMetrics.vp(Space.s4) } }) {
      PillButton({ label: '重试此页', variant: 'tonal', small: true, active: !this.busy,
        onAction: (): void => { this.onRetry(this.group); } })
      PillButton({ label: '打开网页处理', variant: 'ghost', small: true, active: !this.busy,
        onAction: (): void => { this.onOpenPage(this.group); } })
      if (this.group.kind === 'pending') {
        PillButton({ label: '作为直链尝试', variant: 'ghost', small: true, active: !this.busy,
          onAction: (): void => { this.onImportDirect(this.group); } })
      }
    }
    .width('100%')
  }

  @Builder
  private expandRow() {
    Row({ space: Space.s2 }) {
      Text(this.expanded ? '收起' : '展开全部 ' + this.group.pictures.length.toString() + ' 张')
        .fontSize(Font.caption)
        .fontColor(Palette.brand)
        .fontWeight(FontWeight.Medium)
      Glyph({
        glyph: this.expanded ? 'chevronUp' : 'chevronDown',
        glyphSize: 14,
        glyphTone: Palette.brand,
        glyphWeight: 2
      })
    }
    .width('100%')
    .constraintSize({ minHeight: Control.buttonSmall })
    .justifyContent(FlexAlign.Center)
    .borderRadius(Radius.r4)
    .onClick((): void => { this.toggleExpanded(); })
  }

  build() {
    Column({ space: Space.s8 }) {
      if (this.group.pictures.length > 0) {
        Row() {
          Blank()
          Text(this.allSelected() ? '取消全选' : '全选本组')
            .fontSize(Font.aux)
            .lineHeight(Font.auxLine)
            .fontWeight(FontWeight.Medium)
            .fontColor(Palette.brand)
            .constraintSize({ minWidth: Control.buttonSmall, minHeight: Control.buttonSmall })
            .textAlign(TextAlign.Center)
            .padding({ left: Space.s4, right: Space.s4 })
            .borderRadius(Radius.r4)
            .accessibilityText(this.allSelected() ? '取消全选本组' : '全选本组')
            .onClick((): void => { this.onSelectAll(this.group); })
        }
        .width('100%')
      }

      if (this.group.status !== 'ready') {
        Row({ space: Space.s6 }) {
          if (this.group.status === 'loading') {
            LoadingProgress().width(16).height(16).color(Palette.brand)
          } else if (this.group.status === 'failed') {
            Glyph({ glyph: 'alert', glyphSize: 12, glyphTone: Palette.warning, glyphWeight: 2 })
          } else if (this.group.status === 'waiting') {
            Glyph({ glyph: 'clock', glyphSize: 12, glyphTone: Palette.fontTertiary, glyphWeight: 2 })
          }
          Text(this.statusText())
            .fontSize(Font.caption)
            .lineHeight(Font.captionLine)
            .fontColor(this.statusTone())
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        if (this.group.status === 'failed' || this.group.status === 'waiting') {
          this.groupActions()
        }
      }

      if (this.group.pictures.length > 0) {
        Flex({ wrap: FlexWrap.Wrap,
          space: { main: LengthMetrics.vp(Space.s6), cross: LengthMetrics.vp(Space.s6) } }) {
          ForEach(this.visiblePictures(), (picture: PictureItem, index: number) => {
            BatchImageTile({
              picture: picture,
              referer: this.refererOf(picture),
              tileSize: this.cellSize(),
              selectionId: 'batch-select-' + this.group.id + '-' + index.toString(),
              onPreview: (item: PictureItem): void => {
                this.onPreview(this.group.pictures, item.uid,
                  this.group.kind === 'direct' ? '' : this.group.pageUrl);
              },
              onToggle: (uid: string): void => { this.onToggle(this.group.id, uid); }
            })
          }, (picture: PictureItem): string => picture.uid)
        }
        .width('100%')

        if (this.group.pictures.length > this.collapsedLimit()) {
          this.expandRow()
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(Space.s12)
    .backgroundColor(Palette.card)
    .borderRadius(Radius.r12)
  }
}
