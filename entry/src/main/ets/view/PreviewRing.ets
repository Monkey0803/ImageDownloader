import { AnimatorResult } from '@kit.ArkUI';
import { ViewerSlide } from '../model/PreviewAsset';
import { PreviewOverlayState } from '../model/PreviewOverlayState';
import { uiMotion } from '../service/UiMotionController';
import { Motion, Palette, Radius } from '../theme/Tokens';
import { ScreenMetrics, SCREEN_INSETS } from '../theme/Metrics';
import { ResponsiveLayout } from '../util/ResponsiveLayout';
import { PreviewRingLayout, RingPose } from '../util/PreviewRingLayout';
import { PreviewHeader } from './PreviewChrome';
import { Thumb } from './Thumb';

@ComponentV2
struct RingCard {
  @Require @Param slide: ViewerSlide;
  @Require @Param distance: number;
  @Require @Param count: number;
  @Require @Param stageWidth: number;
  @Require @Param stageHeight: number;
  @Require @Param expansion: number;
  @Event select: () => void = (): void => {};
  @Local private aspect: number = 0;

  @Computed
  get pose(): RingPose {
    const ratio: number = this.slide.height > 0 ? this.slide.width / this.slide.height : 0;
    return PreviewRingLayout.pose(this.distance, this.count, this.stageWidth, this.stageHeight,
      this.aspect || ratio, this.expansion);
  }

  build() {
    Stack() {
      Thumb({ src: this.slide.src, referer: this.slide.sourcePage, label: '', fallbackText: '预览失败',
        uncroppedThumbnail: true,
        onDimensions: (src: string, width: number, height: number): void => {
          if (this.slide.src === src && height > 0) { this.aspect = width / height; }
        } })
    }
    .width(this.pose.width).height(this.pose.height)
    .borderRadius(Radius.r6).clip(true)
    .rotate({ x: 0, y: 1, z: 0, angle: this.pose.yaw, perspective: -this.getUIContext().vp2px(this.stageWidth) })
    .translate({ x: this.pose.x, y: this.pose.y })
    .zIndex(Math.round(this.pose.depth * 10000))
    .opacity(0.55 + this.pose.depth * 0.45)
    .onClick((): void => { this.select(); })
    .accessibilityText(this.slide.name)
  }
}

@ComponentV2
export struct PreviewRing {
  @Require @Param slides: ViewerSlide[];
  @Require @Param panels: PreviewOverlayState;
  @Event onExit: () => void = (): void => {};
  @Local private ringPosition: number = 0;
  @Local private center: number = 0;
  @Local private expansion: number = 1;
  @Local private stageWidth: number = 0;
  @Local private stageHeight: number = 0;
  private ringAnimator?: AnimatorResult;
  private origin: number = 0;
  private interrupted: boolean = false;
  private dragging: boolean = false;

  aboutToAppear(): void { this.move(this.panels.ringIndex, 1); }
  aboutToDisappear(): void { this.stop(); }

  private stop(): void {
    const ringAnimator: AnimatorResult | undefined = this.ringAnimator;
    this.ringAnimator = undefined;
    ringAnimator?.cancel();
  }

  private move(value: number, expansion: number): void {
    this.ringPosition = value;
    this.expansion = expansion;
    this.center = PreviewRingLayout.wrap(Math.round(value), this.slides.length);
    this.panels.ringIndex = this.center;
  }

  private settle(target: number): void {
    this.stop();
    const start: number = this.ringPosition;
    const delta: number = target - start;
    const initial: number = this.expansion;
    const finish: number = PreviewRingLayout.wrap(target, this.slides.length);
    if (uiMotion.reduced || (delta === 0 && initial === 1)) {
      this.move(finish, 1);
      return;
    }
    // Ease-out deceleration. Longer throws take more time but never animate one page at a time.
    const duration: number = Math.round(Motion.overlay * Math.max(1, Math.sqrt(Math.abs(delta))));
    const ringAnimator: AnimatorResult = this.getUIContext().createAnimator({
      duration: duration, easing: 'linear', delay: 0, fill: 'forwards', direction: 'normal',
      iterations: 1, begin: 0, end: 1
    });
    this.ringAnimator = ringAnimator;
    ringAnimator.onFrame = (t: number): void => {
      if (this.ringAnimator !== ringAnimator) { return; }
      const remaining: number = (1 - t) * (1 - t);
      const approach: number = Math.max(0, 1 - Math.abs(delta) * remaining);
      this.move(start + delta * (1 - remaining), initial * remaining + (1 - remaining) * approach);
    };
    ringAnimator.onFinish = (): void => {
      if (this.ringAnimator !== ringAnimator) { return; }
      this.ringAnimator = undefined;
      this.move(finish, 1);
    };
    ringAnimator.play();
  }

  private select(index: number): void {
    if (this.interrupted || this.dragging) { return; }
    if (index === this.center) { this.onExit(); return; }
    this.settle(this.ringPosition + PreviewRingLayout.distance(index, this.ringPosition, this.slides.length));
  }

  private touch(event: TouchEvent): void {
    if (event.type === TouchType.Down && event.touches.length === 1) {
      this.interrupted = this.ringAnimator !== undefined;
      this.stop();
      this.dragging = false;
      this.origin = this.ringPosition;
    } else if (event.type === TouchType.Cancel ||
      (event.type === TouchType.Up && this.interrupted && !this.dragging)) {
      this.settle(Math.round(this.ringPosition));
    }
  }

  private stride(): number { return Math.max(1, this.stageWidth * 0.36); }

  private drag(event: GestureEvent): void {
    this.dragging = true;
    if (uiMotion.reduced) { return; }
    const speed: number = Math.abs(event.velocityX) / this.stride();
    // Fade the expansion as velocity approaches one photo per normal transition.
    this.move(this.origin - event.offsetX / this.stride(), Math.max(0, 1 - speed * Motion.normal / 1000));
  }

  private release(event: GestureEvent): void {
    if (uiMotion.reduced) {
      this.settle(Math.round(this.origin) - Math.sign(event.offsetX));
      return;
    }
    this.settle(PreviewRingLayout.destination(this.ringPosition, -event.velocityX / this.stride(),
      Motion.overlay / 1000));
  }

  build() {
    Column() {
      PreviewHeader({ title: '', showTitle: false, showDetails: false, counterActive: false,
        counter: (this.center + 1).toString() + ' / ' + this.slides.length.toString(),
        closeLabel: '退出环形浏览', onClose: this.onExit })
      Stack({ alignContent: Alignment.Center }) {
        ForEach(PreviewRingLayout.visible(this.center, this.slides.length), (index: number) => {
          RingCard({ slide: this.slides[index], count: this.slides.length,
            distance: PreviewRingLayout.distance(index, this.ringPosition, this.slides.length),
            stageWidth: this.stageWidth, stageHeight: this.stageHeight, expansion: this.expansion,
            select: (): void => { this.select(index); } })
        }, (index: number): string => this.slides[index].id)
      }
      .width('100%').layoutWeight(1)
      .onSizeChange((oldSize: SizeOptions, size: SizeOptions): void => {
        this.stageWidth = Number(size.width);
        this.stageHeight = Number(size.height);
      })
      .onTouch((event: TouchEvent): void => { this.touch(event); })
      .gesture(PanGesture({ fingers: 1, direction: PanDirection.Horizontal })
        .onActionStart((event: GestureEvent): void => { this.drag(event); })
        .onActionUpdate((event: GestureEvent): void => { this.drag(event); })
        .onActionEnd((event: GestureEvent): void => { this.release(event); })
        .onActionCancel((): void => { this.settle(Math.round(this.ringPosition)); }))
      .accessibilityGroup(true)
      .accessibilityText('环形浏览，第' + (this.center + 1).toString() + '张，共' + this.slides.length.toString() + '张')
      .accessibilityCustomActions([
        { name: '上一张', onAction: (): void => { this.settle(this.center - 1); } },
        { name: '下一张', onAction: (): void => { this.settle(this.center + 1); } },
        { name: '打开当前照片', onAction: this.onExit }
      ])
    }
    .width('100%').height('100%')
    .padding({ left: SCREEN_INSETS.safeLeft + ResponsiveLayout.pagePadding(ScreenMetrics.width()),
      right: SCREEN_INSETS.safeRight + ResponsiveLayout.pagePadding(ScreenMetrics.width()),
      bottom: SCREEN_INSETS.safeBottom })
    .backgroundColor(Palette.previewCanvas)
    .hitTestBehavior(HitTestMode.Default)
  }
}
