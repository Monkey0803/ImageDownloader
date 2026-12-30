import { image } from '@kit.ImageKit';
import { common } from '@kit.AbilityKit';
import { MovingPhotoView, MovingPhotoViewController, photoAccessHelper } from '@kit.MediaLibraryKit';
import { LivePhoto } from '../service/LivePhoto';
import { StillFrames } from '../service/StillFrames';
import { THUMBNAIL_MOTION, ThumbnailMotionLease } from '../service/ThumbnailMotionBudget';
import { ThumbnailImages, ThumbnailRequest, ThumbnailResult } from '../service/ThumbnailImages';
import { Font, Palette, Radius, Space } from '../theme/Tokens';
import { Glyph } from './Icons';
import { PreviewGeometry, PreviewSize } from '../util/PreviewGeometry';

/** 图库里的实况封面：视频就绪后覆盖在静图上，移除节点即停止播放。 */
@ComponentV2
struct LivePhotoThumb {
  @Param stillFile: string = '';
  @Param motionFile: string = '';
  /** 封面/视频原始宽高；用于把视频按 Cover 放进方格，避免拉伸。 */
  @Param mediaWidth: number = 0;
  @Param mediaHeight: number = 0;
  @Local private movingPhoto: photoAccessHelper.MovingPhoto | undefined = undefined;
  @Local private boxWidth: number = 0;
  @Local private boxHeight: number = 0;
  private controller: MovingPhotoViewController = new MovingPhotoViewController();
  private generation: number = 0;

  aboutToAppear(): void { this.load(); }

  aboutToDisappear(): void {
    this.generation++;
    this.movingPhoto = undefined;
  }

  @Monitor('stillFile', 'motionFile')
  private onSourceChanged(monitor: IMonitor): void { this.load(); }

  private mediaKnown(): boolean { return this.mediaWidth > 0 && this.mediaHeight > 0; }

  /** 覆盖缩略图所需的最小尺寸；宽高都不小于卡片，由根 Stack 裁切。 */
  private cover(): PreviewSize {
    const covered: PreviewSize = PreviewGeometry.cover(
      { width: this.mediaWidth, height: this.mediaHeight },
      { width: this.boxWidth, height: this.boxHeight });
    return covered.width > 0 && covered.height > 0 ? covered : { width: this.boxWidth, height: this.boxHeight };
  }

  private async load(): Promise<void> {
    const generation: number = ++this.generation;
    if (this.stillFile.length === 0 || this.motionFile.length === 0) { return; }
    const context: common.UIAbilityContext =
      this.getUIContext().getHostContext() as common.UIAbilityContext;
    const moving: photoAccessHelper.MovingPhoto | undefined =
      await LivePhoto.load(context, this.stillFile, this.motionFile);
    if (generation !== this.generation || moving === undefined) { return; }
    this.movingPhoto = moving;
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.movingPhoto !== undefined) {
        MovingPhotoView({ movingPhoto: this.movingPhoto, controller: this.controller })
          .width(this.cover().width > 0 ? this.cover().width : '100%')
          .height(this.cover().height > 0 ? this.cover().height : '100%')
          .objectFit(this.mediaKnown() ? ImageFit.Fill : ImageFit.Cover)
          .muted(true)
          .autoPlay(true)
          .repeatPlay(true)
          .hitTestBehavior(HitTestMode.None)
          .onPrepared((): void => { this.controller.startPlayback(); })
      }
    }
    .width('100%')
    .height('100%')
    .clip(true)
    .onSizeChange((oldSize: SizeOptions, newSize: SizeOptions): void => {
      this.boxWidth = Number(newSize.width);
      this.boxHeight = Number(newSize.height);
    })
  }
}

/** Image with a type-badge fallback, mirroring the prototype's <Img>. */
@ComponentV2
export struct Thumb {
  /**
   * @Param：预览页改名后路径会变，裸成员在 V2 里既传不进来也不刷新。
   * @Monitor（V2 的 @Watch，注意它装饰的是**处理方法**、监听 `src`）：**换 src 必须把 failed 复位**。
   * 任务页进预览时 src 先是远程地址（那一张不带 Referer/Cookie，防盗链站会 onError），
   * 落盘后 src 换成沙箱文件 URI；不复位的话组件被复用、`failed` 粘在 true 上，
   * 大图永远停在那个「IMG」文字块上。
   */
  @Param src: string = '';
  @Param referer: string = '';
  @Param label: string = 'IMG';
  /** 远程缩略图被站点拒绝时显示明确状态，原文件仍可下载。 */
  @Param fallbackText: string = '';
  /**
   * 非空时只画这个本地文件的**第 0 帧**。
   *
   * ArkUI 的 Image 会自己播放 GIF / WebP 动图，没有「只播首帧」的开关：图库里几十个格子
   * 同时动画既费电又晃眼。所以动图格子把解码好的首帧交给这里静态绘制（见 service/StillFrames）。
   */
  @Param firstFramePath: string = '';
  /**
   * 图库可见动图自动播放。
   *
   * true 时申请共享播放位，停稳后最多两个可见格子轮换播放；首帧始终保留。
   * 条件渲染移除节点即停止。默认 false，未申请播放的缩略图只画首帧。
   */
  @Param motion: boolean = false;
  /** 实况封面与动态视频的沙箱路径；两者都非空且 motion 为 true 时播放动态部分。 */
  @Param liveStillPath: string = '';
  @Param liveMotionPath: string = '';
  /** 实况封面/视频原始宽高；用于缩略图按 Cover 裁切。 */
  @Param liveMediaWidth: number = 0;
  @Param liveMediaHeight: number = 0;
  /** 类型角标（「动图」「GIF」…）；空串不画。 */
  @Param badge: string = '';
  /** 实况照片等有 HMSymbol 的类型用图标角标，优先于 `badge` 文字。 */
  @Param badgeGlyph: string = '';
  /** 图库将类型角标放在左上角，其他缩略图保持原位置。 */
  @Param badgeTopLeft: boolean = false;
  @Param fit: ImageFit = ImageFit.Cover;
  /** Known cover ratio lets gallery request the correctly cropped thumbnail immediately. */
  @Param preferredAspect: number = 1;
  /** Keep one bounded, static full frame as an animated card changes aspect. */
  @Param uncroppedThumbnail: boolean = false;
  @Event onDimensions: (src: string, width: number, height: number) => void =
    (src: string, width: number, height: number): void => {};
  @Event onReady: (src: string, uri: string) => void = (src: string, uri: string): void => {};
  @Local private thumbnail: string = '';
  private generation: number = 0;
  private alive: boolean = false;
  private framePath: string = '';
  private aspect: number = 1;
  private request: ThumbnailRequest | undefined = undefined;

  @Local private failed: boolean = false;
  @Local private loading: boolean = false;
  @Local private sourceFailed: boolean = false;
  @Local private frame: image.PixelMap | undefined = undefined;
  /** 动图叠层解码失败时只保留首帧，避免反复重试。 */
  @Local private motionFailed: boolean = false;
  @Local private motionPlaying: boolean = false;
  private motionLease: ThumbnailMotionLease | undefined = undefined;

  aboutToAppear(): void {
    this.alive = true;
    this.aspect = this.preferredAspect > 0 ? this.preferredAspect : 1;
    this.loadFrame();
    this.loadThumbnail();
    this.refreshMotion();
  }

  aboutToDisappear(): void {
    this.alive = false; this.generation++; this.request?.cancel();
    this.stopMotion();
    this.frame = undefined;
    if (this.framePath.length > 0) { StillFrames.release(this.framePath); this.framePath = ''; }
  }

  @Monitor('src', 'fit', 'referer', 'preferredAspect', 'uncroppedThumbnail')
  private onSourceChanged(monitor: IMonitor): void {
    this.aspect = this.preferredAspect > 0 ? this.preferredAspect : 1;
    this.motionFailed = false;
    this.loadThumbnail();
    this.refreshMotion();
  }

  @Monitor('motion', 'liveStillPath', 'liveMotionPath')
  private onMotionChanged(monitor: IMonitor): void {
    this.motionFailed = false;
    this.refreshMotion();
  }

  private stopMotion(): void {
    if (this.motionLease !== undefined) { THUMBNAIL_MOTION.release(this.motionLease); }
    this.motionLease = undefined;
    this.motionPlaying = false;
  }

  private refreshMotion(): void {
    this.stopMotion();
    if (!this.alive || !this.motion || this.motionFailed) { return; }
    const live: boolean = this.liveStillPath.length > 0 && this.liveMotionPath.length > 0;
    if (!live && (this.firstFramePath.length === 0 || !this.src.startsWith('file://'))) { return; }
    this.motionLease = THUMBNAIL_MOTION.request((playing: boolean): void => {
      if (this.alive) { this.motionPlaying = playing; }
    });
  }

  private async loadThumbnail(): Promise<void> {
    this.request?.cancel();
    const request: ThumbnailRequest = new ThumbnailRequest();
    this.request = request;
    const token: number = ++this.generation;
    this.failed = false;
    this.sourceFailed = false;
    this.loading = false;
    this.thumbnail = '';
    if (this.firstFramePath.length > 0) { return; }
    const cacheDir: string = this.getUIContext().getHostContext()?.cacheDir ?? '';
    const src: string = this.src;
    if (src.length === 0) { return; }
    this.loading = true;
    const result: ThumbnailResult = await ThumbnailImages.load(src, cacheDir, this.aspect,
      this.fit === ImageFit.Contain, request, this.referer, this.uncroppedThumbnail);
    if (!this.alive || token !== this.generation) { return; }
    this.thumbnail = result.uri;
    this.failed = result.uri.length === 0;
    this.loading = false;
    if (result.uri.length > 0 && src === this.src) { this.onReady(src, result.uri); }
    if (result.uri.length > 0 && result.width > 0 && result.height > 0) {
      this.onDimensions(src, result.width, result.height);
    }
  }

  @Monitor('firstFramePath')
  private onFirstFrameChanged(monitor: IMonitor): void {
    this.loadFrame();
    this.loadThumbnail();
    this.refreshMotion();
  }

  /**
   * 取首帧：命中缓存就直接画，否则异步解码一次。
   *
   * 解码回来时**再确认一次路径没变**：网格滚动会复用组件，晚到的结果不能画到别的图上。
   */
  private loadFrame(): void {
    this.frame = undefined;
    if (this.framePath.length > 0) { StillFrames.release(this.framePath); this.framePath = ''; }
    if (!this.alive) { return; }
    if (this.firstFramePath.length > 0) {
      this.framePath = this.firstFramePath;
      StillFrames.retain(this.framePath);
    }
    if (this.firstFramePath.length === 0) {
      this.frame = undefined;
      return;
    }
    const cached: image.PixelMap | undefined = StillFrames.cachedFrame(this.firstFramePath);
    if (cached !== undefined) {
      this.frame = cached;
      return;
    }
    const path: string = this.firstFramePath;
    StillFrames.stillFrame(path).then((frame: image.PixelMap | undefined): void => {
      if (this.alive && frame !== undefined && path === this.firstFramePath) {
        this.frame = frame;
      }
    });
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.frame !== undefined) {
        Image(this.frame)
          .width('100%')
          .height('100%')
          .objectFit(this.fit)
      } else if (this.thumbnail.length > 0 && !this.failed) {
        Image(this.thumbnail)
          .width('100%')
          .height('100%')
          .objectFit(this.fit)
          .onError(() => {
            this.failed = true;
          })
      } else if (!this.uncroppedThumbnail && this.src.startsWith('file://') && !this.sourceFailed && this.firstFramePath.length === 0) {
        // Show a bounded decode immediately while the cropped grid thumbnail is prepared.
        Image(this.src)
          .width('100%')
          .height('100%')
          .sourceSize({ width: 512, height: 512 })
          .objectFit(this.fit)
          .onError(() => {
            this.sourceFailed = true;
          })
      } else if (this.loading) {
        LoadingProgress()
          .width(18)
          .height(18)
          .color(Palette.fontTertiary)
      } else if (this.uncroppedThumbnail && this.failed) {
        Text('重试').fontSize(Font.caption).fontColor(Palette.brand)
          .accessibilityText('重新加载缩略图')
          .onClick((): void => { this.loadThumbnail(); })
      } else {
        Text(this.fallbackText.length > 0 ? this.fallbackText : this.label)
          .fontSize(Font.caption)
          .fontWeight(FontWeight.Bold)
          .fontColor(Palette.fontTertiary)
      }

      // 动图 / 实况自动播放：静态首帧先占位，动态层就绪后覆盖；移除节点即停止。
      if (this.motionPlaying && this.liveStillPath.length > 0 && this.liveMotionPath.length > 0) {
        LivePhotoThumb({ stillFile: this.liveStillPath, motionFile: this.liveMotionPath,
          mediaWidth: this.liveMediaWidth, mediaHeight: this.liveMediaHeight })
      } else if (this.motionPlaying && this.firstFramePath.length > 0 && !this.motionFailed && this.src.startsWith('file://')) {
        Image(this.src)
          .width('100%')
          .height('100%')
          .objectFit(this.fit)
          .sourceSize({ width: 512, height: 512 })
          .hitTestBehavior(HitTestMode.None)
          .onError((): void => { this.motionFailed = true; this.stopMotion(); })
      }

      if (this.badge.length > 0 || this.badgeGlyph.length > 0) {
        Column() {
          Row() {
            if (this.badgeGlyph.length > 0) {
              Glyph({ glyph: this.badgeGlyph, glyphSize: 13, glyphTone: Palette.white, glyphWeight: 2.4 })
            } else {
              Text(this.badge)
                .fontSize(Font.caption)
                .lineHeight(Font.captionLine)
                .fontWeight(FontWeight.Bold)
                .fontColor(Palette.white)
            }
          }
          .height(17)
          .padding({ left: Space.s8, right: Space.s8 })
          .borderRadius(Radius.full)
          .backgroundColor('#6B000000')
          .accessibilityText(this.badgeGlyph.length > 0 ? '实况照片' : this.badge)
        }
        .width('100%')
        .height('100%')
        .alignItems(this.badgeTopLeft ? HorizontalAlign.Start : HorizontalAlign.End)
        .justifyContent(this.badgeTopLeft ? FlexAlign.Start : FlexAlign.End)
        .padding(this.badgeTopLeft ? { left: 5, top: 5 } : { right: 5, bottom: 5 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Palette.cardSunken)
    .onSizeChange((oldSize: SizeOptions, newSize: SizeOptions): void => {
      const width: number = Number(newSize.width);
      const height: number = Number(newSize.height);
      if (!this.uncroppedThumbnail && width > 0 && height > 0 && Math.abs(width / height - this.aspect) > 0.02) {
        this.aspect = width / height;
        this.loadThumbnail();
      }
    })
  }
}
