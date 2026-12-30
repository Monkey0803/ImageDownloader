import { Glyph } from './Icons';
import { IconButton } from './Widgets';
import { Control, Font, Palette, Space } from '../theme/Tokens';
import { ScreenMetrics, SCREEN_INSETS } from '../theme/Metrics';
import { ResponsiveLayout } from '../util/ResponsiveLayout';
import { MediaFormat } from '../service/MediaFormat';

/**
 * 预览页上下工具栏的暗色渐变。
 *
 * 预览页已经隐藏系统栏，工具栏直接贴在图片上；用「黑 → 透明」渐变代替整块半透明背景，
 * 图片不会被一条硬边切断，也不会在顶部/底部留下色块。
 */
export class PreviewChrome {
  static topGradient(): LinearGradientOptions {
    return {
      angle: 180,
      colors: [[Palette.previewFadeSolid, 0], [Palette.previewFadeSoft, 0.45], [Color.Transparent, 1]]
    };
  }

  static bottomGradient(): LinearGradientOptions {
    return {
      angle: 180,
      colors: [[Color.Transparent, 0], [Color.Transparent, 0.08], [Palette.previewFadeSoft, 0.6], [Palette.previewFadeSolid, 1]]
    };
  }
}

/** Header shared by downloaded and discovered image previews. */
@ComponentV2
export struct PreviewHeader {
  @Require @Param title: string;
  @Param counter: string = '';
  @Param showCounter: boolean = true;
  @Param showTitle: boolean = true;
  @Param showLivePhoto: boolean = false;
  @Param livePhotoToggleable: boolean = false;
  @Param livePhotoCover: boolean = false;
  @Param showRing: boolean = false;
  @Param closeLabel: string = '关闭图片预览';
  @Event onRing: () => void = (): void => {};
  @Param counterActive: boolean = true;
  @Param emphasized: boolean = false;
  @Param detailsLabel: string = '图片详情';
  @Param showDetails: boolean = true;
  @Event onNavigation: () => void = (): void => {};
  @Event onDetails: () => void = (): void => {};
  @Event onLivePhotoToggle: () => void = (): void => {};
  @Event onClose: () => void = (): void => {};

  private suffix(): string {
    const extension: string = MediaFormat.extensionOf(this.title);
    return extension.length > 0 && extension.length <= 16 && this.title.toLowerCase().endsWith('.' + extension)
      ? this.title.substring(this.title.length - extension.length - 1) : '';
  }

  @Builder
  private fileTitle() {
    Flex({ alignItems: ItemAlign.Center }) {
      Text(this.title.substring(0, this.title.length - this.suffix().length))
        .fontSize(Font.body).lineHeight(Font.bodyLine)
        .fontWeight(this.emphasized ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(Palette.white).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        .ellipsisMode(EllipsisMode.CENTER).flexShrink(1)
      if (this.suffix().length > 0) {
        Text(this.suffix()).fontSize(Font.body).lineHeight(Font.bodyLine)
          .fontWeight(this.emphasized ? FontWeight.Medium : FontWeight.Normal)
          .fontColor(Palette.white).maxLines(1).flexShrink(0)
      }
    }.layoutWeight(1).accessibilityGroup(true).accessibilityText(this.title)
  }

  private stacked(): boolean {
    return ResponsiveLayout.stackedDetails(ScreenMetrics.width(), SCREEN_INSETS.fontScale)
      || (this.showLivePhoto && this.showCounter && ScreenMetrics.width() < 400);
  }

  build() {
    Column({ space: Space.s8 }) {
      if (this.showTitle && this.stacked()) {
        Row() { this.fileTitle() }.width('100%')
      }
      Row({ space: this.emphasized ? Space.s4 : Space.s8 }) {
        if (this.showTitle && !this.stacked()) {
          this.fileTitle()
        } else {
          Blank()
        }
        if (this.showLivePhoto) {
          if (this.livePhotoToggleable) {
            IconButton({ glyph: this.livePhotoCover ? 'image' : 'livephoto', glyphSize: 21,
              tone: Palette.white, plain: true, diameter: 40,
              accessibilityLabel: this.livePhotoCover ? '播放实况' : '查看实况封面',
              onAction: this.onLivePhotoToggle })
          } else {
            Row() {
              Glyph({ glyph: 'livephoto', glyphSize: 21, glyphTone: Palette.white })
            }
            .width(40).height(40).alignItems(VerticalAlign.Center).justifyContent(FlexAlign.Center)
            .accessibilityText('动态图片')
          }
        }
        if (this.showCounter) {
          Text(this.counter)
            .fontSize(Font.aux)
            .fontColor(this.emphasized ? Palette.previewSecondary : Palette.white)
            .margin({ right: this.emphasized ? Space.s4 : 0 })
            .padding(Space.s6).constraintSize({ minHeight: Control.buttonSmall, minWidth: Control.buttonSmall })
            .flexShrink(1).accessibilityText(this.counterActive ? '打开缩略图导航，' + this.counter : this.counter)
            .onClick((): void => { if (this.counterActive) { this.onNavigation(); } })
        }
        if (this.showRing) {
          IconButton({ glyph: 'layers', tone: Palette.white, plain: true,
            accessibilityLabel: '打开环形浏览', onAction: this.onRing })
        }
        if (this.showDetails) {
          IconButton({ glyph: 'info', glyphSize: this.emphasized ? 21 : 20, tone: Palette.white,
            plain: true, diameter: 40, accessibilityLabel: this.detailsLabel,
            onAction: this.onDetails })
        }
        IconButton({ glyph: 'close', glyphSize: 20, diameter: 40, plain: true,
          tone: Palette.white, accessibilityLabel: this.closeLabel, onAction: this.onClose })
      }.width('100%').alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding({ left: Space.s16, right: Space.s16, top: ScreenMetrics.overlayTopInset(),
      bottom: this.emphasized ? Space.s8 : Space.s12 })
  }
}

/** Controls on the dark image canvas use explicit contrast, independent of the app theme. */
@ComponentV2
export struct PreviewButton {
  @Require @Param label: string;
  @Param icon: string = '';
  @Param small: boolean = true;
  @Param variant: string = 'tonal';
  @Param active: boolean = true;
  @Event onAction: () => void = (): void => {};

  build() {
    Button({ type: ButtonType.Capsule }) {
      Row({ space: Space.s8 }) {
        if (this.icon.length > 0) {
          Glyph({ glyph: this.icon, glyphSize: 18, glyphTone: this.active ? Palette.white : Palette.previewSecondary })
        }
        Text(this.label).fontSize(Font.buttonSmall).fontWeight(FontWeight.Medium)
          .fontColor(this.active ? Palette.white : Palette.previewSecondary).maxLines(2).lineHeight(Font.buttonSmallLine)
      }.padding({ left: 12, right: 12 })
    }
    .constraintSize({ minHeight: this.small ? Control.previewButton : Control.previewButtonLarge })
    .padding({ top: Space.s6, bottom: Space.s6 })
    .backgroundColor(this.variant === 'primary' ? Palette.primaryButton : Palette.previewSurface)
    .enabled(this.active).accessibilityText(this.label)
    .onClick((): void => { this.onAction(); })
  }
}
