import { uiMotion } from '../service/UiMotionController';
import { PreviewOverlayState } from '../model/PreviewOverlayState';
/*
 * Cards.ets — the prototype's data-bound components.
 *
 * Ported from designs/image-downloader-ui/ui.jsx, screen-tasks.jsx and
 * screen-library.jsx. Components receive ArkUI V2 state and event callbacks;
 * screen ViewModels own queue actions and local thumbnail selection.
 */

import { fileUri } from '@kit.CoreFileKit';
import { LengthMetrics } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { MovingPhotoView, MovingPhotoViewController, photoAccessHelper } from '@kit.MediaLibraryKit';
import { DownloadItem, failureKindOf, PictureItem, ZipItem } from '../model/Models';
import { BatchView } from '../model/BatchView';
import { LivePhoto } from '../service/LivePhoto';
import { MediaFormat } from '../service/MediaFormat';
import { AppMenu } from './AppMenu';
import { MenuItemSpec, MenuSpec } from './MenuSpec';
import {
  Control, Motion, Font, formatBytes, formatMoment, kindOf, Palette, percentOf, Radius, Shadow, Space
} from '../theme/Tokens';
import { Glyph } from './Icons';
import { IconButton, PillButton, ProgressBar, StatusChip } from './Widgets';
import { ScreenMetrics, SCREEN_INSETS } from '../theme/Metrics';
import { ResponsiveLayout } from '../util/ResponsiveLayout';
import { Thumb } from './Thumb';
import { GalleryAspect } from '../util/GalleryAspect';
import { PreviewGeometry, PreviewSize } from '../util/PreviewGeometry';
import { PreviewTransition } from '../util/PreviewTransition';
import { AnimatedPreviewImage, AnimationDockActions, AnimationToolbarAction, ZoomablePreviewImage } from './ImageSurface';
import { ViewerSlide } from '../model/PreviewAsset';
import { PreviewChrome } from './PreviewChrome';
import { PreviewBrowser, PreviewShellState } from './PreviewBrowser';
export { Thumb } from './Thumb';
export { AnimatedPreviewImage, ZoomablePreviewImage, LocalPreviewImage } from './ImageSurface';
export { PreviewStrip, PreviewThumbnail } from './PreviewStrip';

/** One selectable tile of the discover image grid. */
@ComponentV2
export struct SelectTile {
  @Require @Param picture: PictureItem;
  @Param thumbnailSource: string = '';
  @Param sourcePage: string = '';
  @Param index: number = 0;
  @Param downloadState: string = 'new';
  /** 图片点击进入预览；角上的选择按钮由父组件处理。 */
  @Event onOpen: (uid: string) => void = () => {
  };
  @Event onDimensions: (url: string, width: number, height: number) => void =
    (url: string, width: number, height: number): void => {};
  @Event onThumbnail: (uid: string, url: string, uri: string) => void =
    (uid: string, url: string, uri: string): void => {};

  /**
   * 发现页的角标：实况照片包用 HMSymbol 的实况图标，GIF / WebP 写格式名。
   *
   * 这里只能读**远程地址的扩展名**（图片还没下载，拿不到字节），所以只说「这是 GIF」，
   * 不断言「它会动」—— 是否动图要下完读文件头才知道，图库那边标的才是「动图」。
   */
  private isLiveBadge(): boolean {
    return this.picture.kind === 'livephoto' || MediaFormat.isLivepicStill(this.picture.url);
  }

  private badge(): string {
    if (this.isLiveBadge()) {
      return '';
    }
    const extension: string = MediaFormat.extensionOf(this.picture.url);
    return MediaFormat.isAnimatedExt(extension) ? extension.toUpperCase() : '';
  }

  private badgeGlyph(): string {
    return this.isLiveBadge() ? 'livephoto' : '';
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Thumb({ src: this.thumbnailSource || this.picture.url, referer: this.sourcePage,
        label: kindOf(this.picture.name), badge: this.badge(), badgeGlyph: this.badgeGlyph(),
        fallbackText: '预览不可用',
        onDimensions: (url: string, width: number, height: number): void => {
          if (url === (this.thumbnailSource || this.picture.url)) {
            this.onDimensions(this.picture.url, width, height);
          }
        },
        onReady: (url: string, uri: string): void => {
          if (url === (this.thumbnailSource || this.picture.url)) {
            this.onThumbnail(this.picture.uid, this.picture.url, uri);
          }
        } })

      // 图片网格不在系统材质生效区域，选择反馈使用普通静态蒙层。
      if (this.picture.selected) {
        Row().width('100%').height('100%').borderRadius(Radius.r4)
          .backgroundColor(Palette.brandSoft)
      }

      if (this.downloadState !== 'new') {
        Row() {
          Text(this.downloadState === 'active' ? '下载中' : '已下载')
            .fontSize(Font.caption).fontWeight(FontWeight.Bold).fontColor(Palette.white)
            .padding({ left: Space.s8, right: Space.s8, top: 2, bottom: 2 })
            .borderRadius(Radius.full).backgroundColor('#B3000000')
        }.width('100%').justifyContent(FlexAlign.Start).padding({ left: 5, top: 5 })
      }

      // the prototype's bottom-left index badge
      Row() {
        Text(this.picture.width > 0 && this.picture.height > 0
          ? this.picture.width.toString() + '×' + this.picture.height.toString() : '尺寸未知')
          .fontSize(Font.caption)
          .fontColor(Palette.white)
          .backgroundColor('#8C000000')
          .borderRadius(4)
          .padding({ left: 3, right: 3 })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
      .padding({ top: 5, right: 5 })

      Column() {
        Text((this.index + 1) < 10 ? '0' + (this.index + 1).toString() : (this.index + 1).toString())
          .fontSize(Font.caption)
          .lineHeight(Font.captionLine)
          .fontWeight(FontWeight.Bold)
          .fontColor(Palette.white)
          .height(17)
          .padding({ left: Space.s8, right: Space.s8 })
          .borderRadius(Radius.full)
          .backgroundColor('#6B000000')
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
      .justifyContent(FlexAlign.End)
      .padding({ left: 5, bottom: 5 })
    }
    .width('100%')
    .aspectRatio(1)
    .borderRadius(Radius.r4)
    .clip(true)
    .onClick(() => {
      this.onOpen(this.picture.uid);
    })
  }
}

/** One completed download in the gallery grid. */
@ComponentV2
export struct ShotTile {
  @Require @Param missingOriginal: boolean;
  @Require @Param recoveringMissing: boolean;
  @Require @Param image: DownloadItem;
  @Param selecting: boolean = false;
  @Param selected: boolean = false;
  /** 三列方形裁切：忽略原始比例，统一 1:1 并按方形中心裁切缩略图。 */
  @Param square: boolean = false;
  /** 图库动图自动播放的总开关（页签 + 页面可见 + 应用前台 + 用户设置）。 */
  @Param motionEnabled: boolean = true;
  @Local private tileVisible: boolean = false;
  /** Thumb 真正画在卡片上的缓存缩略图；打开预览时作为共享转场的首帧。 */
  @Local private thumbnailUri: string = '';
  private thumbnailSource: string = '';
  @Event onOpen: (image: DownloadItem, thumbnailUri: string) => void = () => {
  };

  /**
   * 画哪张图。
   *
   * 实况照片的记录里 `path` 是原始 `.livp` 包（Image 画不出来），封面要用解包出来的静图；
   * 解包失败时退回包名占位（Thumb 会显示「LIVP」文字块），至少不是一片空白。
   */
  private coverPath(): string {
    if (this.image.kind === 'livephoto' && this.image.stillPath.length > 0) {
      return this.image.stillPath;
    }
    return this.image.path;
  }

  /** 动图交给 Thumb 画首帧；实况照片的静图本身是静态的，不需要。 */
  private firstFramePath(): string {
    if (this.image.kind === 'livephoto' || !this.image.animated) {
      return '';
    }
    return this.image.path;
  }

  private isLiveBadge(): boolean {
    return this.image.kind === 'livephoto' || MediaFormat.isLivepicStill(this.image.url);
  }

  private badge(): string {
    if (this.isLiveBadge()) { return ''; }
    if (this.image.animated) { return '动图'; }
    return this.image.hdr ? 'HDR' : '';
  }

  private badgeGlyph(): string {
    return this.isLiveBadge() ? 'livephoto' : '';
  }

  /** 预览不可用时仍按真实比例占位，避免整行高度跳动。 */
  private tileRatio(): number {
    return this.square ? 1 : 1 / GalleryAspect.heightRatio(this.image.imageWidth, this.image.imageHeight);
  }

  private previewAspect(): number {
    return this.square ? 1 : 1 / GalleryAspect.heightRatio(this.image.imageWidth, this.image.imageHeight);
  }

  build() {
    Column() {
      Stack() {
        if (this.recoveringMissing || this.missingOriginal) {
          Text(this.recoveringMissing ? '重新下载中' : '文件缺失')
            .fontSize(Font.aux).fontColor(Palette.fontSecondary)
            .width('100%').height('100%').textAlign(TextAlign.Center)
            .backgroundColor(Palette.cardSunken)
        } else {
          Thumb({
            src: fileUri.getUriFromPath(this.coverPath()),
            label: kindOf(this.image.name),
            onReady: (src: string, uri: string): void => {
              this.thumbnailSource = src;
              this.thumbnailUri = uri;
            },
            firstFramePath: this.firstFramePath(),
            motion: this.motionEnabled && this.tileVisible
              && (this.image.kind === 'livephoto'
                ? this.image.stillPath.length > 0 && this.image.motionPath.length > 0
                : this.image.animated),
            liveStillPath: this.image.kind === 'livephoto' ? this.image.stillPath : '',
            liveMotionPath: this.image.kind === 'livephoto' ? this.image.motionPath : '',
            liveMediaWidth: this.image.kind === 'livephoto' ? this.image.imageWidth : 0,
            liveMediaHeight: this.image.kind === 'livephoto' ? this.image.imageHeight : 0,
            badge: this.badge(),
            badgeGlyph: this.badgeGlyph(),
            badgeTopLeft: true,
            preferredAspect: this.previewAspect()
          })
        }
        if (this.selecting) {
          Column() {
            Stack() {
              Glyph({ glyph: this.selected ? 'checkCircle' : 'circle', glyphSize: 20,
                glyphTone: this.selected ? Palette.brand : Palette.fontPrimary })
            }
            .width(28).height(28)
          }
          .width('100%').height('100%')
          .alignItems(HorizontalAlign.End)
          .justifyContent(FlexAlign.End)
          .padding({ right: Space.s8, bottom: Space.s8 })
        }
      }
      .width('100%')
      .aspectRatio(this.tileRatio())
      .borderRadius(Radius.r6)
      .clip(true)
      .sharedTransition(PreviewTransition.sharedId(this.image.id), {
        duration: uiMotion.duration(Motion.overlay), curve: Curve.EaseOut, type: SharedTransitionEffectType.Exchange
      })
      // 只让至少 60% 可见的格子播放；WaterFlow 预加载区与半露出的格子保持首帧。
      .onVisibleAreaChange([0.0, 0.6], (isVisible: boolean, ratio: number): void => {
        this.tileVisible = isVisible && ratio >= 0.6;
      })
      .accessibilityText(this.image.name)
      .accessibilitySelected(this.selecting && this.selected)
      .onClick(() => {
        const source: string = fileUri.getUriFromPath(this.coverPath());
        this.onOpen(this.image, this.thumbnailSource === source ? this.thumbnailUri : '');
      })

    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}

/** One single (non-batch) download task. */
@ComponentV2
export struct TaskCard {
  @Require @Param task: DownloadItem;
  @Param thumbnailSource: string = '';
  @Param firstFramePath: string = '';
  /** 任务页的动图/实况自动播放（页签 + 页面/前后台 + 用户设置）。 */
  @Param motionEnabled: boolean = true;
  @Local private thumbVisible: boolean = false;
  /** 同质列表（筛选到单一状态）不显示重复的状态胶囊。 */
  @Param showStatus: boolean = true;
  @Event onRetryDelivery: (task: DownloadItem) => void = () => {};
  @Event onPause: (task: DownloadItem) => void = () => {
  };
  @Event onResume: (task: DownloadItem) => void = () => {
  };
  @Event onCancel: (task: DownloadItem) => void = () => {
  };
  @Event onRetry: (task: DownloadItem) => void = () => {
  };
  /** 仅 Wi-Fi 等待时改用移动网络重新下载（会从头开始）。 */
  @Event onRetryMobile: (task: DownloadItem) => void = () => {
  };
  /** 打开这条下载的来源网页（过期登录 / 防盗链失败时重新登录）。 */
  @Event onOpenSource: (task: DownloadItem) => void = () => {
  };
  /** 打开设置页（写盘 / 权限类失败）。 */
  @Event onOpenSettings: (task: DownloadItem) => void = () => {
  };
  @Event onLocate: (task: DownloadItem) => void = () => {
  };
  /**
   * 点缩略图看大图。
   *
   * 任务页不再提供改名入口（`onRename` 已删）：这里是下载队列，改名归图库 ——
   * 大图页从任务进来时也不显示「重命名」。
   */
  @Event onOpen: (task: DownloadItem) => void = () => {
  };

  private isActive(): boolean {
    return this.task.status === 'queued' || this.task.status === 'starting'
      || this.task.status === 'running' || this.task.status === 'waiting' || this.task.status === 'paused'
      || this.task.status === 'packing';
  }

  private meta(): string {
    if (this.task.status === 'running') {
      // 服务器没给 Content-Length 时 total 为 0：只报已接收与速度，不显示恒为 0% 的定量进度。
      const unknownTotal: boolean = this.task.total <= 0;
      let label: string = unknownTotal
        ? '已接收 ' + formatBytes(this.task.processed)
        : formatBytes(this.task.processed) + ' / ' + formatBytes(this.task.total)
          + ' · ' + percentOf(this.task.processed, this.task.total).toString() + '%';
      if (this.task.speedBps > 0 && this.task.etaSeconds > 0) {
        const remaining: string = this.task.etaSeconds < 60
          ? this.task.etaSeconds.toString() + ' 秒'
          : Math.ceil(this.task.etaSeconds / 60).toString() + ' 分钟';
        label += ' · ' + formatBytes(this.task.speedBps) + '/秒 · 约 ' + remaining;
      } else if (this.task.speedBps > 0) {
        label += ' · ' + formatBytes(this.task.speedBps) + '/秒';
      }
      return label;
    }
    if (this.task.status === 'queued') {
      return '等待并发空位 · ' + formatBytes(this.task.total);
    }
    if (this.task.status === 'starting') {
      return '正在建立连接 · ' + formatBytes(this.task.total);
    }
    if (this.task.status === 'waiting') {
      const progress: string = formatBytes(this.task.processed)
        + (this.task.total > 0 ? ' / ' + formatBytes(this.task.total) : '');
      if (this.task.waitReason === 'wifi') { return '等待 Wi-Fi · ' + progress; }
      if (this.task.waitReason === 'retry') { return '等待自动重试 · ' + progress; }
      if (this.task.waitReason === 'resource') { return '等待系统资源 · ' + progress; }
      return '等待网络或系统资源 · ' + progress;
    }
    if (this.task.status === 'paused') {
      return '已暂停 · ' + formatBytes(this.task.processed) + ' / ' + formatBytes(this.task.total);
    }
    if (this.task.status === 'completed') {
      if (this.task.finishedAt > 0) {
        const moment: string = formatMoment(this.task.finishedAt, Date.now());
        return this.task.size > 0 ? formatBytes(this.task.size) + ' · ' + moment : moment;
      }
      return this.task.size > 0 ? formatBytes(this.task.size) : '';
    }
    if (this.task.status === 'cancelled') {
      return '已取消';
    }
    return '';
  }

  /** Delivery 的默认说明与 meta 重复，任务卡不再重复一遍。 */
  private receiptText(): string {
    return this.task.receipt.message === '原件保存在应用内' ? '' : this.task.receipt.message;
  }

  /** 把回执说明收成一行，避免每张完成卡多出一行固定文案。 */
  @Builder
  private receiptLine(receipt: string) {
    if (receipt.length > 0) {
      Text(receipt)
        .fontSize(Font.caption)
        .lineHeight(Font.captionLine)
        .fontColor(Palette.fontSecondary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
  }

  /**
   * 尺寸 / 时间 / 错误合并为一行。
   *
   * 参数在这里传进来（而不是在 builder 里反复调 `meta()`）：一次 build 只格式化一次。
   */
  @Builder
  private infoRow(meta: string) {
    if (meta.length > 0 || this.task.error.length > 0) {
      Row({ space: Space.s8 }) {
        if (meta.length > 0) {
          Text(meta)
            .fontSize(Font.caption)
            .lineHeight(Font.captionLine)
            .fontColor(Palette.fontTertiary)
        }
        if (meta.length > 0 && this.task.error.length > 0) {
          Text('·')
            .fontSize(Font.caption)
            .fontColor(Palette.fontTertiary)
        }
        if (this.task.error.length > 0) {
          Text(this.task.error)
            .fontSize(Font.caption)
            .lineHeight(Font.captionLine)
            .fontColor(Palette.warning)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
        }
      }
      .width('100%')
    }
  }

  private stacked(): boolean {
    return ResponsiveLayout.stackedDetails(ScreenMetrics.width(), SCREEN_INSETS.fontScale);
  }

  @Builder
  private thumbnail() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Thumb({ src: this.thumbnailSource, firstFramePath: this.firstFramePath,
        motion: this.motionEnabled && this.thumbVisible && this.task.status === 'completed'
          && (this.task.kind === 'livephoto'
            ? this.task.stillPath.length > 0 && this.task.motionPath.length > 0
            : this.task.animated),
        liveStillPath: this.task.kind === 'livephoto' ? this.task.stillPath : '',
        liveMotionPath: this.task.kind === 'livephoto' ? this.task.motionPath : '',
        liveMediaWidth: this.task.kind === 'livephoto' ? this.task.imageWidth : 0,
        liveMediaHeight: this.task.kind === 'livephoto' ? this.task.imageHeight : 0,
        label: kindOf(this.task.name) })

      if (this.task.kind === 'livephoto') {
        Row() {
          Glyph({ glyph: 'livephoto', glyphSize: 12, glyphTone: Palette.white, glyphWeight: 2.4 })
        }
        .height(15)
        .padding({ left: 3, right: 3 })
        .backgroundColor('#8C000000')
        .borderRadius(4)
        .margin({ right: 3, bottom: 3 })
        .accessibilityText('实况照片')
      } else {
        Text(kindOf(this.task.name))
          .fontSize(Font.caption)
          .lineHeight(Font.captionLine)
          .fontWeight(FontWeight.Bold)
          .fontColor(Palette.white)
          .backgroundColor('#8C000000')
          .borderRadius(4)
          .padding({ left: 4, right: 4 })
          .margin({ right: 3, bottom: 3 })
      }
    }
    .width(Math.max(48, (kindOf(this.task.name).length * Font.caption + Space.s8) * SCREEN_INSETS.fontScale))
    .height(Math.max(48, (kindOf(this.task.name).length * Font.caption + Space.s8) * SCREEN_INSETS.fontScale))
    .borderRadius(Radius.r6)
    .clip(true)
    .onVisibleAreaChange([0.0, 0.6], (isVisible: boolean, ratio: number): void => {
      this.thumbVisible = isVisible && ratio >= 0.6;
    })
    .onClick(() => {
      this.onOpen(this.task);
    })
  }

  @Builder
  private details() {
    Column({ space: Space.s4 }) {
      Row({ space: Space.s8 }) {
        Text(this.task.name)
          .fontSize(Font.body)
          .lineHeight(Font.bodyLine)
          .fontWeight(FontWeight.Medium)
          .fontColor(Palette.fontPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .ellipsisMode(EllipsisMode.CENTER)
          .layoutWeight(1)
        if (this.showStatus) {
          StatusChip({ status: this.task.status })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      if (this.isActive() && this.task.total > 0) {
        ProgressBar({ value: percentOf(this.task.processed, this.task.total) })
      }

      if (this.task.recoveryMessage.length > 0 && this.isActive()) {
        Text(this.task.recoveryMessage).fontSize(Font.caption).fontColor(Palette.fontSecondary)
      }
      if (this.task.status === 'completed') {
        this.receiptLine(this.receiptText())
        if (this.task.exportedAt > 0) {
          Text('曾导出 · ' + formatMoment(this.task.exportedAt, Date.now()))
            .fontSize(Font.caption).fontColor(Palette.fontSecondary)
        }
        if (this.task.receipt.status === 'failed' || this.task.receipt.status === 'cancelled'
          || this.task.receipt.status === 'interrupted') {
          PillButton({ label: '重试另存', variant: 'ghost', small: true,
            onAction: (): void => { this.onRetryDelivery(this.task); } })
        }
      }

      this.infoRow(this.meta())
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .onClick((): void => {
      if (this.task.status === 'completed') { this.onOpen(this.task); }
    })
  }

  @Builder
  private actionItems() {
    if (this.task.status === 'running') {
      IconButton({
        glyph: 'pause', glyphSize: 18, diameter: 38, plain: true,
        accessibilityLabel: '暂停下载',
        onAction: () => { this.onPause(this.task); }
      })
    }
    if (this.task.status === 'paused') {
      IconButton({
        glyph: 'play', glyphSize: 18, diameter: 38, plain: true,
        accessibilityLabel: '继续下载',
        onAction: () => { this.onResume(this.task); }
      })
    }
    if (this.isActive()) {
      IconButton({
        glyph: 'close', glyphSize: 18, diameter: 38, plain: true,
        accessibilityLabel: '取消下载',
        onAction: () => {
          this.onCancel(this.task);
        }
      })
    }
    if (this.task.status === 'waiting' && this.task.waitReason === 'wifi') {
      PillButton({
        label: '移动网络', icon: 'download', small: true, variant: 'tonal',
        onAction: (): void => { this.onRetryMobile(this.task); }
      })
    }
    if (this.task.status === 'failed' && this.task.sourcePage.startsWith('http')
      && ['auth', 'missing'].includes(failureKindOf(this.task.error))) {
      PillButton({
        label: '来源页', icon: 'eye', small: true, variant: 'ghost',
        onAction: (): void => { this.onOpenSource(this.task); }
      })
    }
    if (this.task.status === 'failed' && failureKindOf(this.task.error) === 'storage') {
      PillButton({
        label: '设置', icon: 'sliders', small: true, variant: 'ghost',
        onAction: (): void => { this.onOpenSettings(this.task); }
      })
    }
    if (this.task.status === 'failed' || this.task.status === 'cancelled') {
      PillButton({
        label: '重试', icon: 'retry', small: true, variant: 'tonal',
        onAction: () => {
          this.onRetry(this.task);
        }
      })
    }
    if (this.task.status === 'completed') {
      IconButton({
        glyph: 'chevronRight', glyphSize: 18, diameter: 38, plain: true,
        accessibilityLabel: '在图库中查看',
        onAction: () => {
          this.onLocate(this.task);
        }
      })
    }
  }

  @Builder
  private actions() {
    if (this.stacked()) {
      Flex({ wrap: FlexWrap.Wrap, space: { main: LengthMetrics.vp(Space.s2), cross: LengthMetrics.vp(Space.s8) },
        alignItems: ItemAlign.Center }) {
        this.actionItems()
      }.width('100%')
    } else {
      Row({ space: Space.s2 }) { this.actionItems() }
    }
  }

  build() {
    Column({ space: Space.s8 }) {
      if (this.stacked()) {
        this.thumbnail()
        this.details()
        Column() { this.actions() }.width('100%')
      } else {
        Row({ space: Space.s12 }) {
          this.thumbnail()
          Column() { this.details() }.layoutWeight(1)
          this.actions()
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
    }
    .padding(Space.s8)
    .width('100%')
    .borderRadius(Radius.r12)
    .backgroundColor(Palette.card)
    .shadow(Shadow.card())
  }
}


/** The ZIP batch in flight, with its stacked member preview. */
@ComponentV2
export struct BatchCard {
  /**
   * @Prop：批次进度（done / failed / status）是运行时变的，普通成员在 V1 下刷不进来。
   * 之前只是「碰巧」能更新 —— 外层 ForEach 的 key 里带了 done/failed，数字一变就整卡重建。
   */
  @Param view: BatchView = new BatchView();
  @Event onRetry: (view: BatchView) => void = () => {
  };
  @Event onDismiss: (view: BatchView) => void = () => {
  };
  /**
   * 点这摞缩略图看大图，入口规则和单任务卡一致（`openViewer(..., false)`：不给改名）。
   *
   * 打包卡只会出现在「还在下载 / 打包失败」这两种状态 —— 打成功的批次已经变成压缩包、
   * 从任务页消失了，那时成员图也已被删除。所以这里总是能取到至少一个成员。
   */
  @Event onOpen: (view: BatchView) => void = () => {
  };

  /** A failed batch explains itself instead of showing a progress line. */
  private failed(): boolean {
    return this.view.status === 'failed' && this.view.error.length > 0;
  }

  private meta(): string {
    if (this.failed()) {
      return this.view.error;
    }
    if (this.view.status === 'packing') {
      return '正在压缩为 ZIP…';
    }
    if (this.view.status === 'waiting') {
      return '等待网络或系统资源 · ' + this.view.done.toString() + '/' + this.view.total.toString() + ' 张';
    }
    return '正在下载 · ' + this.view.done.toString() + '/' + this.view.total.toString() + ' 张';
  }

  build() {
    Column({ space: Space.s12 }) {
      Row({ space: Space.s12 }) {
        Stack({ alignContent: Alignment.TopStart }) {
          ForEach(this.view.thumbs, (thumb: string, index: number) => {
            Stack() {
              Thumb({ src: thumb })
            }
            .width(42)
            .height(42)
            .borderRadius(Radius.r4)
            .clip(true)
            .border({ width: 1.5, color: Palette.card, radius: Radius.r4 })
            .offset({ x: index * 7, y: index * 7 })
          }, (thumb: string, index: number) => thumb + index.toString())

          Text(this.view.total.toString())
            .fontSize(Font.caption)
            .lineHeight(Font.bodyLine)
            .fontWeight(FontWeight.Bold)
            .fontColor(Palette.white)
            .textAlign(TextAlign.Center)
            .constraintSize({ minWidth: 22 })
            .height(22)
            .padding({ left: 5, right: 5 })
            .borderRadius(Radius.full)
            .backgroundColor(Palette.primaryButton)
            .border({ width: 2, color: Palette.card, radius: Radius.full })
            .offset({ x: 42, y: 40 })
        }
        .width(56)
        .height(56)
        .onClick(() => {
          this.onOpen(this.view);
        })

        Column({ space: Space.s8 }) {
          Row({ space: Space.s8 }) {
            Text(this.view.name)
              .fontSize(Font.body)
              .lineHeight(Font.bodyLine)
              .fontWeight(FontWeight.Medium)
              .fontColor(Palette.fontPrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .ellipsisMode(EllipsisMode.CENTER)
              .layoutWeight(1)
            StatusChip({ status: this.view.status })
          }
          .width('100%')

          Row({ space: Space.s8 }) {
            Text(this.meta())
              .fontSize(Font.caption)
              .lineHeight(Font.captionLine)
              .fontColor(this.failed() ? Palette.warning : Palette.fontTertiary)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            if (this.view.failed > 0 && !this.failed()) {
              Text('·')
                .fontSize(Font.caption)
                .fontColor(Palette.fontTertiary)
              Text(this.view.failed.toString() + ' 张失败')
                .fontSize(Font.caption)
                .lineHeight(Font.captionLine)
                .fontColor(Palette.warning)
            }
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        // A failed batch is the only dead end in this list, so it carries its
        // own way out: retry the whole batch, or dissolve it and let its
        // images fall back to the task list.
        if (this.view.status === 'failed') {
          Row({ space: Space.s2 }) {
            IconButton({
              glyph: 'retry', glyphSize: 18, diameter: 34, plain: true,
              onAction: () => {
                this.onRetry(this.view);
              }
            })
            IconButton({
              glyph: 'close', glyphSize: 18, diameter: 34, plain: true,
              onAction: () => {
                this.onDismiss(this.view);
              }
            })
          }
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.view.status !== 'failed') {
        ProgressBar({
          value: this.view.status === 'packing' ? 96 : Math.round((this.view.done / Math.max(1, this.view.total)) * 100),
          striped: this.view.status === 'packing'
        })
      }
    }
    .width('100%')
    .padding(Space.s12)
    .borderRadius(Radius.r12)
    .backgroundColor(Palette.card)
    .shadow(Shadow.card())
  }
}

/** Stacked preview of an archive's members. */
@ComponentV2
export struct ArchiveStack {
  /** @Param：父组件传缩略图路径列表。 */
  @Param thumbs: string[] = [];

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      ForEach(this.thumbs, (thumb: string, index: number) => {
        Stack() {
          Thumb({ src: thumb })
        }
        .width(42)
        .height(42)
        .borderRadius(Radius.r4)
        .clip(true)
        .border({ width: 1.5, color: Palette.card, radius: Radius.r4 })
        .offset({ x: index * 7, y: index * 7 })
      }, (thumb: string, index: number) => thumb + index.toString())

      if (this.thumbs.length === 0) {
        Stack() {
          Glyph({ glyph: 'archive', glyphSize: 20, glyphTone: Palette.fontTertiary, glyphWeight: 1.7 })
        }
        .width(42)
        .height(42)
        .borderRadius(Radius.r4)
        .backgroundColor(Palette.cardSunken)
      }
    }
    .width(56)
    .height(56)
  }
}

/** One ZIP archive. */
@ComponentV2
export struct ArchiveCard {
  @Require @Param zip: ZipItem;
  @Event onRetryDelivery: (zip: ZipItem) => void = () => {};
  @Event onExtract: (zip: ZipItem) => void = () => {};
  @Param selecting: boolean = false;
  @Param selected: boolean = false;
  @Event onSelect: (zip: ZipItem) => void = () => {
  };
  @Event onRename: (zip: ZipItem) => void = () => {
  };
  @Event onExport: (zip: ZipItem) => void = () => {
  };
  @Event onShare: (zip: ZipItem) => void = () => {
  };
  @Event onDelete: (zip: ZipItem) => void = () => {
  };

  build() {
    Column() {
      Row({ space: Space.s12 }) {
        ArchiveStack({ thumbs: this.zip.thumbs })

        if (this.selecting) {
          Glyph({ glyph: this.selected ? 'checkCircle' : 'circle', glyphSize: 20,
            glyphTone: this.selected ? Palette.brand : Palette.fontSecondary })
        }

        Column({ space: Space.s2 }) {
          Text(this.zip.name)
            .fontSize(Font.body)
            .lineHeight(Font.bodyLine)
            .fontWeight(FontWeight.Bold)
            .fontColor(Palette.fontPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
              .ellipsisMode(EllipsisMode.CENTER)
          Text(this.zip.imageCount.toString() + (this.zip.imported ? ' 个文件 · ' : ' 张图片 · ') + formatBytes(this.zip.size))
            .fontSize(Font.aux)
            .lineHeight(Font.auxLine)
            .fontColor(Palette.fontSecondary)
          if (this.zip.receipt.message.length > 0) {
            Text(this.zip.receipt.message).fontSize(Font.caption).fontColor(Palette.fontSecondary)
          }
          if (this.zip.exportedAt > 0) {
            Text('曾导出 · ' + formatMoment(this.zip.exportedAt, Date.now()))
              .fontSize(Font.caption).fontColor(Palette.fontSecondary)
          }
          if (!this.selecting && (this.zip.receipt.status === 'failed' || this.zip.receipt.status === 'interrupted')) {
            PillButton({ label: '重试另存', variant: 'ghost', small: true,
              onAction: (): void => { this.onRetryDelivery(this.zip); } })
          }
          Row({ space: Space.s4 }) {
            Text(formatMoment(this.zip.createdAt, Date.now()))
              .fontSize(Font.aux)
              .lineHeight(Font.auxLine)
              .fontColor(Palette.fontSecondary)
            if (this.zip.failedCount > 0) {
              Text('· ' + this.zip.failedCount.toString() + ' 张下载失败未打包')
                .fontSize(Font.aux)
                .lineHeight(Font.auxLine)
                .fontColor(Palette.warning)
            }
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      if (!this.selecting) {
        Row({ space: Space.s4 }) {
          IconButton({
            glyph: 'archive', glyphSize: 20, diameter: 40, plain: true,
            accessibilityLabel: '解压',
            onAction: (): void => { this.onExtract(this.zip); }
          })
          IconButton({
            glyph: 'pencil', glyphSize: 20, diameter: 40, plain: true,
            accessibilityLabel: '重命名',
            onAction: () => {
              this.onRename(this.zip);
            }
          })
          IconButton({
            glyph: 'export', glyphSize: 20, diameter: 40, plain: true,
            accessibilityLabel: '导出',
            onAction: () => {
              this.onExport(this.zip);
            }
          })
          IconButton({
            glyph: 'share', glyphSize: 20, diameter: 40, plain: true,
            accessibilityLabel: '分享',
            onAction: () => {
              this.onShare(this.zip);
            }
          })
          Blank()
          IconButton({
            glyph: 'trash', glyphSize: 20, diameter: 40, plain: true, tone: Palette.warning,
            accessibilityLabel: '删除压缩包',
            onAction: () => {
              this.onDelete(this.zip);
            }
          })
        }
        .width('100%')
        .margin({ top: Space.s12 })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(Space.s12)
    .borderRadius(Radius.r12)
    .backgroundColor(Palette.card)
    .shadow(Shadow.card())
    .onClick((): void => {
      if (this.selecting) { this.onSelect(this.zip); }
    })
  }
}

/**
 * 实况照片的一页：优先用系统的动态照片组件播放，装不起来就退回收到的静图。
 *
 * **为什么由组件自己加载**：`photoAccessHelper.MovingPhoto` 是原生句柄，既不能用 @Prop
 * 传（对象类型会走深拷贝，句柄会被拷坏），也不能靠普通成员刷新（V1 不把新值刷进无装饰器
 * 成员，见 AGENT.md 坑 3）。而这一页的数据（`stillFile` / `motionFile`）是 @Prop、随列表刷新变，
 * 组件按 ForEach 的 key 重建，加载一次就够。
 *
 * 失败不是错误：MOV/HEVC 能不能解，取决于设备解码器；能看的封面图一定会画出来。
 */
@ComponentV2
export struct LivePhotoSlide {
  /** 沙箱路径，不是 URI：`LivePhoto.load` 只认路径（见 service/LivePhoto.ets）。
   *  名字避开 `motionPath` —— 那是 ArkUI 通用属性（路径动画），会报成员冲突。 */
  @Param stillFile: string = '';
  @Param motionFile: string = '';
  @Param posterUri: string = '';
  /** 媒体（封面/视频）原始宽高；非 0 时用它给播放器一个不变形的居中框。 */
  @Param mediaWidth: number = 0;
  @Param mediaHeight: number = 0;
  @Param active: boolean = true;
  @Param backgroundMode: string = 'auto';
  @Param controlsVisible: boolean = true;
  @Param controlsBottom: number = 80;
  @Param coverMode: boolean = false;
  @Param allowDismiss: boolean = false;
  @Event onDismiss: () => void = (): void => {};
  @Event onTapImage: () => void = (): void => {};
  @Event onZoomChange: (zoomed: boolean) => void = (zoomed: boolean): void => {};
  @Event onCoverModeChange: (cover: boolean) => void = (cover: boolean): void => {};
  @Event onReady: () => void = (): void => {};
  @Local private movingPhoto: photoAccessHelper.MovingPhoto | undefined = undefined;
  /** 动态部分装不起来时的那句说明；空串不显示。 */
  @Local private problem: string = '';
  @Local private boxWidth: number = 0;
  @Local private boxHeight: number = 0;
  private alive: boolean = false;
  private loadGeneration: number = 0;
  /**
   * 播放控制器。
   *
   * 不能只靠 `.autoPlay(true)`：真机（PLR-AL00，HarmonyOS 7）实测它不会自己开播，
   * 画面停在封面上，用户以为这是个静态图。资源准备好之后显式 `startPlayback()`
   * 才真的动起来；点一下画面也能重新播放。
   */
  private controller: MovingPhotoViewController = new MovingPhotoViewController();

  aboutToAppear(): void {
    this.alive = true;
    const generation: number = ++this.loadGeneration;
    const still: string = this.stillFile;
    const motion: string = this.motionFile;
    if (still.length === 0 || motion.length === 0) {
      this.problem = '这个实况照片包没有解出静图与视频';
      return;
    }
    const context: common.UIAbilityContext =
      this.getUIContext().getHostContext() as common.UIAbilityContext;
    LivePhoto.load(context, still, motion)
      .then((moving: photoAccessHelper.MovingPhoto | undefined): void => {
        if (!this.alive || generation !== this.loadGeneration) { return; }
        if (moving !== undefined) {
          this.movingPhoto = moving;
          return;
        }
        this.problem = '本机无法播放这段实况视频，已显示封面图';
      });
  }

  aboutToDisappear(): void {
    this.alive = false;
    this.loadGeneration++;
    this.controller.stopPlayback();
    this.onZoomChange(false);
  }

  private mediaKnown(): boolean { return this.mediaWidth > 0 && this.mediaHeight > 0; }

  private enterCoverMode(): void {
    if (!this.active || this.stillFile.length === 0) { return; }
    this.controller.stopPlayback();
    this.onCoverModeChange(true);
    this.onZoomChange(false);
  }

  @Monitor('active')
  private onActiveChanged(monitor: IMonitor): void {
    if (!this.active) {
      this.controller.stopPlayback();
      this.onZoomChange(false);
    }
  }

  @Monitor('coverMode')
  private onCoverModeChanged(monitor: IMonitor): void {
    if (this.coverMode) { this.controller.stopPlayback(); }
  }

  /** 媒体在可用区域内的等比尺寸；尺寸未知时退回整块区域。 */
  private fitted(): PreviewSize {
    const fitted: PreviewSize = PreviewGeometry.fit(
      { width: this.mediaWidth, height: this.mediaHeight },
      { width: this.boxWidth, height: this.boxHeight });
    return fitted.width > 0 && fitted.height > 0 ? fitted : { width: this.boxWidth, height: this.boxHeight };
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.active && this.coverMode) {
        ZoomablePreviewImage({ imageId: 'live-cover:' + this.stillFile,
          path: this.stillFile,
          fallbackUri: this.posterUri.length > 0 ? this.posterUri : fileUri.getUriFromPath(this.stillFile),
          label: '实况封面', active: this.active,
          backgroundMode: this.backgroundMode,
          controlsVisible: this.controlsVisible,
          controlsBottom: this.controlsBottom,
          showFitControls: false,
          compactFitControls: true,
          allowDismiss: this.allowDismiss,
          onDismiss: this.onDismiss,
          onTapImage: this.onTapImage,
          onZoomChange: (zoomed: boolean): void => { this.onZoomChange(zoomed); } })
      } else if (this.active && this.movingPhoto !== undefined) {
        MovingPhotoView({ movingPhoto: this.movingPhoto, controller: this.controller })
          .width(this.fitted().width > 0 ? this.fitted().width : '100%')
          .height(this.fitted().height > 0 ? this.fitted().height : '100%')
          .objectFit(this.mediaKnown() ? ImageFit.Fill : ImageFit.Contain)
          .transition(TransitionEffect.asymmetric(TransitionEffect.OPACITY, TransitionEffect.IDENTITY)
            .animation({ duration: uiMotion.duration(Motion.normal), curve: Curve.EaseOut }))
          .muted(false)
          .autoPlay(true)
          .repeatPlay(true)
          .onPrepared((): void => {
            this.onReady();
            this.controller.startPlayback();
          })
          .onError((): void => {
            this.problem = '本机无法播放这段实况视频，已显示封面图';
          })
          .onClick((): void => {
            this.controller.startPlayback();
          })
      } else {
        if (this.posterUri.length > 0) {
          Image(this.posterUri)
            .width(this.fitted().width > 0 ? this.fitted().width : '100%')
            .height(this.fitted().height > 0 ? this.fitted().height : '100%')
            .objectFit(ImageFit.Contain)
        } else {
          Thumb({ src: fileUri.getUriFromPath(this.stillFile), fit: ImageFit.Contain })
        }
      }

      if (this.problem.length > 0) {
        Column() {
          Text(this.problem)
            .fontSize(Font.aux)
            .lineHeight(Font.auxLine)
            .fontColor('#B3FFFFFF')
            .textAlign(TextAlign.Center)
            .padding({ left: Space.s12, right: Space.s12, top: Space.s8, bottom: Space.s8 })
            .borderRadius(Radius.r12)
            .backgroundColor('#66000000')
        }
        .width('100%')
        .height('100%')
        .alignItems(HorizontalAlign.Center)
        .justifyContent(FlexAlign.End)
        .padding({ left: Space.s16, right: Space.s16, bottom: Space.s16 })
      }

    }
    .width('100%')
    .height('100%')
    .onSizeChange((oldSize: SizeOptions, newSize: SizeOptions): void => {
      this.boxWidth = Number(newSize.width);
      this.boxHeight = Number(newSize.height);
    })
    .parallelGesture(GestureGroup(GestureMode.Exclusive,
      TapGesture({ count: 2 }).onAction((): void => {
        if (!this.coverMode) { this.enterCoverMode(); }
      }),
      TapGesture({ count: 1 }).onAction((): void => {
        if (this.active && !this.coverMode) { this.onTapImage(); }
      })
    ))
  }
}

/**
 * Full-screen image preview with its action bar.
 *
 * 由 HDS 大图目的地（pages/Viewer.ets）使用：不要在 Index 根内容里当浮层用 —— 那样系统返回键
 * 会直接退出应用（页面栈里只有 Index），需求就是为此改成推一个新页面。
 *
 * `slides` / `index` 改成 **`@Param` + `@Event onIndexChange`**（V2 没有 `@Link`）：`index` 由预览页
 * 传下来单向驱动，左右滑动由中间的 Swiper 通过 `onIndexChange` 回写，预览页据此换标题、提示与
 * 文件操作的目标；列表本身也会随商店刷新（改名、删除）而变，两边照样联动。
 * `hint` / `renameAllowed` / `actionable` 是 `@Param`。
 */
@ComponentV2
export struct ImageViewer {
  @Require @Param panels: PreviewOverlayState;
  @Param foreground: boolean = true;
  /** 可以左右滑的那一批图；只有一张时就是普通大图。 */
  @Require @Param slides: ViewerSlide[];
  /** 当前是第几张；滑动手势通过 `onIndexChange` 回写，这里只读。 */
  @Require @Param index: number;
  /** 仅图库磁贴入口传入；任务页为空串，自动退回普通页面转场。 */
  @Param transitionId: string = '';
  /** 图库入口当前显示的缩略图，只给最初打开的那一页作为首帧占位。 */
  @Param posterId: string = '';
  @Param posterUri: string = '';
  /** 改名只在图库里开放；从任务页进来的预览不显示这一项。 */
  @Param renameAllowed: boolean = true;
  /** 文件还没落盘（任务还在下载 / 已失败）时只放大图，不给文件操作。 */
  @Param actionable: boolean = true;
  /** 已完成记录的应用内原件丢失时，显示恢复与删记录操作。 */
  @Param missingFile: boolean = false;
  @Param canRecoverMissing: boolean = false;
  /** 操作区被收起时的解释文案；空则不显示。 */
  @Param hint: string = '';
  @Local private dockWidth: number = 360;
  // 安全区改读 V2 单例：@StorageProp 在 @ComponentV2 里非法（报 10905339）。
  /** 滑动换图时把新下标交回预览页（V2 里双向数据流的标准写法）。 */
  @Event onIndexChange: (index: number) => void = () => {
  };
  @Event onClose: () => void = () => {
  };
  @Event onRename: () => void = () => {
  };
  @Event onSaveToGallery: () => void = () => {
  };
  @Event onShare: () => void = () => {
  };
  @Event onExport: () => void = () => {
  };
  @Event onDelete: () => void = () => {
  };
  @Event onRecoverMissing: () => void = () => {
  };
  @Event onDeleteMissing: () => void = () => {
  };
  @Event onEdit: (id: string) => void = (id: string): void => {};

  /** 当前这一页；列表为空或索引越界时返回 undefined（调用处用 ?? 兜底）。 */
  private current(): ViewerSlide | undefined {
    if (this.index < 0 || this.index >= this.slides.length) {
      return undefined;
    }
    return this.slides[this.index];
  }

  private moreMenuSpec(state: PreviewShellState): MenuSpec {
    const items: MenuItemSpec[] = [];
    if (this.dockWidth < 340 && this.current()?.localPath && !this.current()?.animated && !this.current()?.stillPath) {
      items.push(new MenuItemSpec('fit-screen', '适合屏幕', (): void => state.requestFit('screen'))
        .withIcon('scan'));
      items.push(new MenuItemSpec('fit-native', '原始像素', (): void => state.requestFit('native'))
        .withIcon('image'));
    }
    if (this.renameAllowed) {
      items.push(new MenuItemSpec('rename', '重命名', (): void => this.onRename()).withIcon('pencil'));
    }
    items.push(new MenuItemSpec('export', '导出到系统目录', (): void => this.onExport()).withIcon('export'));
    items.push(new MenuItemSpec('delete', '移入最近删除', (): void => this.onDelete())
      .withIcon('trash').markDanger());
    return new MenuSpec(items);
  }

  @Builder
  private moreMenu(state: PreviewShellState) {
    AppMenu(this.moreMenuSpec(state));
  }

  @Builder
  private moreAction(state: PreviewShellState) {
    Button({ type: ButtonType.Normal }) {
      Column({ space: Space.s4 }) {
        Glyph({ glyph: 'list', glyphSize: 21, glyphTone: '#E6FFFFFF', glyphWeight: 1.7 })
        Text('更多').fontSize(Font.caption).lineHeight(Font.captionLine).maxLines(2).textAlign(TextAlign.Center)
          .fontColor('#E6FFFFFF')
      }.padding({ top: Space.s4, bottom: Space.s4 })
    }
    .layoutWeight(1).constraintSize({ minHeight: Control.previewAction }).padding({ left: Space.s2, right: Space.s2, top: 0, bottom: 0 }).backgroundColor(Color.Transparent)
    .accessibilityText('更多操作').borderRadius(Radius.r6)
    .bindMenu(this.moreMenu(state), { placement: Placement.TopRight })
  }

  @Builder
  private action(glyph: string, label: string, danger: boolean, act: () => void): void {
    Button({ type: ButtonType.Normal }) {
    Column({ space: Space.s4 }) {
      Glyph({
        glyph: glyph,
        glyphSize: 21,
        glyphTone: danger ? '#F2826E' : '#E6FFFFFF',
        glyphWeight: 1.7
      })
      Text(label)
        .fontSize(Font.caption).lineHeight(Font.captionLine).maxLines(2).textAlign(TextAlign.Center)
        .fontColor(danger ? '#F2826E' : '#E6FFFFFF')
    }
    .padding({ top: Space.s4, bottom: Space.s4 })
    }
    .layoutWeight(1).constraintSize({ minHeight: Control.previewAction }).padding({ left: Space.s2, right: Space.s2, top: 0, bottom: 0 }).backgroundColor(Color.Transparent)
    .accessibilityText(label).borderRadius(Radius.r6)
    .onClick(() => {
      act();
    })
  }

  @Builder
  private slideContent(slide: ViewerSlide, slideIndex: number, state: PreviewShellState) {
    Stack({ alignContent: Alignment.Center }) {
      if (slide.stillPath.length > 0 && slide.motionPath.length > 0) {
        LivePhotoSlide({ stillFile: slide.stillPath, motionFile: slide.motionPath,
          posterUri: slide.id === this.posterId ? this.posterUri : '',
          mediaWidth: slide.width, mediaHeight: slide.height,
          active: this.foreground && slideIndex === this.index && !this.panels.comparison,
          backgroundMode: state.backgroundMode,
          controlsVisible: state.controlsVisible && !this.panels.tools,
          controlsBottom: state.dockHeight,
          coverMode: state.livePhotoCover,
          allowDismiss: !this.panels.tools && !this.panels.navigation,
          onDismiss: this.onClose,
          onTapImage: (): void => { state.toggleControls(this.panels); },
          onCoverModeChange: (cover: boolean): void => { state.setLivePhotoCover(cover); },
          onZoomChange: (value: boolean): void => { state.zoomed = value; } })
      } else if (slide.localPath.length > 0 && !slide.animated) {
        ZoomablePreviewImage({ imageId: slide.id, path: slide.localPath, fallbackUri: slide.src,
          posterUri: slide.id === this.posterId ? this.posterUri : '',
          readingKey: 'local:' + slide.id, allowDismiss: !this.panels.tools && !this.panels.navigation,
          onDismiss: this.onClose,
          label: slide.label,
          active: this.foreground && slideIndex === this.index && !this.panels.comparison,
          prefetch: this.foreground && !this.panels.comparison && slide.localPath.length > 0
            && Math.abs(slideIndex - this.index) === 1,
          controlsVisible: state.controlsVisible && !this.panels.tools,
          controlsBottom: state.dockHeight,
          showFitControls: false,
          fitCommand: state.fitCommand,
          backgroundMode: state.backgroundMode,
          onTapImage: (): void => { state.toggleControls(this.panels); },
          onZoomChange: (value: boolean): void => { state.zoomed = value; } })
      } else {
        AnimatedPreviewImage({ onTapImage: (): void => { state.toggleControls(this.panels); }, src: slide.src,
          localPath: slide.localPath, name: slide.name,
          posterUri: slide.id === this.posterId ? this.posterUri : '',
          controlsVisible: state.controlsVisible && !this.panels.tools,
          controlsBottom: state.dockHeight,
          backgroundMode: state.backgroundMode,
          active: this.foreground && slideIndex === this.index && !this.panels.comparison,
          onZoomChange: (value: boolean): void => { state.zoomed = value; },
          allowDismiss: !this.panels.tools && !this.panels.navigation, onDismiss: this.onClose,
          dockedControls: slide.animated,
          bottomActions: (actions: AnimationDockActions): void => { this.actionDock(actions, state); } })
          .width('100%').height('100%')
      }
    }
    .width('100%').height('100%')
    .sharedTransition(slide.id === this.transitionId ? PreviewTransition.sharedId(slide.id) : '', {
      duration: uiMotion.duration(Motion.overlay), curve: Curve.EaseOut, type: SharedTransitionEffectType.Exchange
    })
  }

  @Builder
  private bottomDock(state: PreviewShellState) {
    if (!this.animationDocked()) {
      Column() {
        this.actionDock(new AnimationDockActions(), state)
      }
      .width('100%')
      .padding({ top: Space.s24 })
      .linearGradient(PreviewChrome.bottomGradient())
      .hitTestBehavior(HitTestMode.None)
    }
  }

  private animationDocked(): boolean {
    const slide: ViewerSlide | undefined = this.current();
    return slide !== undefined && slide.animated
      && !(slide.stillPath.length > 0 && slide.motionPath.length > 0);
  }

  @Builder
  private actionDock(actions: AnimationDockActions, state: PreviewShellState) {
    Column() {
      if (actions.notice.length > 0 || this.hint.length > 0) {
        Text(actions.notice.length > 0 ? actions.notice : this.hint)
          .fontSize(Font.aux)
          .lineHeight(Font.auxLine)
          .fontColor('#B3FFFFFF')
          .textAlign(TextAlign.Center)
          .width('100%')
          .padding({ left: Space.s24, right: Space.s24, top: Space.s12 })
      }
      if (this.actionable) {
        Row() {
          if (this.dockWidth >= 340 && this.current()?.localPath && !this.current()?.animated && !this.current()?.stillPath) {
            this.action('scan', '适合屏幕', false, (): void => { state.requestFit('screen'); })
            this.action('image', '原始像素', false, (): void => { state.requestFit('native'); })
          }
          if (actions.available) {
            if (actions.canPause) {
              AnimationToolbarAction({ actions: actions }).layoutWeight(1)
            }
            AnimationToolbarAction({ actions: actions, frameAction: true }).layoutWeight(1)
          }
          this.action('download', '存相册', false, this.onSaveToGallery)
          this.action('share', '分享', false, this.onShare)
          this.moreAction(state)
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceAround)
        .padding({ top: Space.s12, bottom: Space.s24 })
      } else if (this.missingFile) {
        Row() {
          if (this.canRecoverMissing) {
            this.action('download', '重新下载', false, this.onRecoverMissing)
          }
          this.action('trash', '删除记录', true, this.onDeleteMissing)
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceAround)
        .padding({ top: Space.s12, bottom: Space.s24 })
      } else {
        Column().height(Space.s24)
      }
    }.width('100%')
      .onSizeChange((oldSize: SizeOptions, newSize: SizeOptions): void => {
        // 底部渐变层额外留了 24vp 渐隐头，缩放控件要一起让开。
        state.dockHeight = Number(newSize.height) + Space.s24;
        this.dockWidth = Number(newSize.width);
      })
  }

  private detailsMaterialAllowed(): boolean {
    const slide: ViewerSlide | undefined = this.current();
    return slide !== undefined && slide.downloaded && slide.localPath.length > 0
      && !slide.animated && slide.motionPath.length === 0;
  }

  build() {
    PreviewBrowser({
      panels: this.panels,
      foreground: this.foreground,
      slides: this.slides,
      index: this.index,
      showTitle: true,
      emphasized: true,
      showCounter: this.slides.length > 1,
      livePhoto: (this.current()?.animated ?? false) || (this.current()?.motionPath.length ?? 0) > 0,
      livePhotoToggleable: (this.current()?.motionPath.length ?? 0) > 0,
      detailsLabel: '图片详情与工具',
      detailsToggle: false,
      detailsMaterialAllowed: this.detailsMaterialAllowed(),
      showFitInTools: false,
      compareAssets: this.slides,
      onIndexChange: (next: number): void => { this.onIndexChange(next); },
      onClose: (): void => { this.onClose(); },
      onEdit: (id: string): void => { this.onEdit(id); },
      slideContent: (slide: ViewerSlide, slideIndex: number, state: PreviewShellState): void => {
        this.slideContent(slide, slideIndex, state);
      },
      bottomDock: (state: PreviewShellState): void => { this.bottomDock(state); }
    })
  }
}
