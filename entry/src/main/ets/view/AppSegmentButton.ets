/*
 * AppSegmentButton.ets — 全应用唯一的分段控件（基于系统 SegmentButtonV2，状态管理 V2）。
 *
 * 改造前工程里有三套并存实现：`Widgets.Segmented`（手写）、`Widgets.LibrarySegment`
 * （内联 CapsuleSegmentButtonV2）、以及各面板里成组的 `PillButton`。它们各自处理选中配色、
 * 材质降级和宽度，改一处要跟着改一片。这里收成一个组件，调用方只给「标签 + 当前下标」。
 *
 * 颜色策略（AGENT.md 坑 10 真机实测的结论，不要为了「统一」改掉）：
 *   - 选中项永远是设计稿的品牌色字 + segOn 药丸，**开不开材质都一样**。系统材质只管组件背景板，
 *     选中项不会跟着反色；留空就会掉回系统蓝底 + 近黑字。
 *   - 未选中项：材质档用 sys.color.font_primary（跟随反色），兜底档用 Palette.fontSecondary。
 *
 * 材质（config.material）：
 *   由调用方按「用户开关 + 材质类型」决定；设备能力与应用级开关由 MaterialController 兜底。
 *   官方 FAQ：组件级沉浸材质只在 Navigation / NavDestination 标题栏、横向 Tabs 底部 TabBar 内渲染，
 *   页面内容区设置后没有视觉效果也不报错。所以内容区调用方保持 false，走玻璃兜底。
 *
 * 宽度（AGENT.md 坑 10）：
 *   SegmentButtonV2 不支持通用属性 / 通用事件，直接挂 .width() / .padding() 无效且不报错；
 *   它内部把宽度撑满父容器、再按项数平分。所以宽度由本组件的外层 Column 承担（config.width），
 *   需要「跟着文字走」的窄胶囊时，用 segmentCapsuleWidth() 按最宽标签算好再传。
 */

import {
  CapsuleSegmentButtonV2,
  ColorMetrics,
  LengthMetrics,
  SegmentButtonV2ItemOptions,
  SegmentButtonV2Items,
  TextModifier
} from '@kit.ArkUI';
import { SettingSelect } from './Widgets';
import { MaterialController } from '../service/MaterialController';
import { SCREEN_INSETS } from '../theme/Metrics';
import { ResponsiveLayout } from '../util/ResponsiveLayout';
import { Control, Font, Palette, Radius, Space } from '../theme/Tokens';

export interface SegmentConfig {
  /**
   * 是否启用系统材质背景板；默认 false。
   * 只在标题栏 / 底部 TabBar 等生效区域传 true，内容区传了也不会渲染（见文件头）。
   */
  material?: boolean;
  /**
   * 紧凑密度标记；dense/compact 恢复原28vp项高与32vp外框，默认档沿用系统高度。
   * 字体使用 fp 并跟随系统缩放；调用方不能依赖固定高度容纳大字体。
   */
  dense?: boolean;
  /**
   * 兼容旧调用的紧凑标记；不再缩小字号和触控高度。
   * 五项以上筛选应使用横向可滚动布局，不能通过压缩字号塞进窄窗口。
   */
  compact?: boolean;
  /** 组件根宽度；默认 '100%'，作用在外层容器上。 */
  width?: Length;
  /** 背板圆角（vp）；默认 Radius.full。 */
  radius?: number;
}

/** Compatibility entry: actual item font and live font scale always determine the minimum width. */
export function segmentCapsuleWidth(labels: string[], fontSize: number, itemPadding: number): number {
  return ResponsiveLayout.segmentWidth(labels, Math.max(Font.caption, fontSize), itemPadding, SCREEN_INSETS.fontScale);
}

@ComponentV2
export struct AppSegmentButton {
  @Local private measuredWidth: number = 0;
  @Param labels: string[] = [];
  @Param selectedIndex: number = 0;
  @Param config: SegmentConfig = {};
  @Event onSelectedIndexChange: (index: number) => void = (index: number): void => {
  };

  /**
   * items 只在标签变化时重建。
   *
   * 直接每次 build 都 new 一个 SegmentButtonV2Items 会让系统组件反复吃新数组（切换时闪），
   * 而「历史 12 / 收藏 3」这种带计数的标签又必须能刷新，所以用标签串做缓存键。
   */
  private cachedKey: string = '';
  private cachedItems: SegmentButtonV2Items = new SegmentButtonV2Items([]);

  private items(): SegmentButtonV2Items {
    const key: string = this.labels.join('\u0001');
    if (key !== this.cachedKey) {
      const options: SegmentButtonV2ItemOptions[] = [];
      for (let i: number = 0; i < this.labels.length; i += 1) {
        const option: SegmentButtonV2ItemOptions = { text: this.labels[i],
          textModifier: new TextModifier().minFontScale(1).maxFontScale(2) };
        options.push(option);
      }
      this.cachedItems = new SegmentButtonV2Items(options);
      this.cachedKey = key;
    }
    return this.cachedItems;
  }

  /**
   * 是否真的走材质模式。
   *
   * 三个条件：调用方要开、设备支持沉浸材质、应用级没被 DISABLE。
   * 内容区即使传了 true 也只会退回系统默认背板（官方限制），所以调用方不要图省事一律传 true。
   */
  private materialMode(): boolean {
    return this.config.material === true && MaterialController.glassSupported()
      && MaterialController.appMaterialOn();
  }

  private itemFontColor(material: boolean): ColorMetrics {
    try {
      return material
        ? ColorMetrics.resourceColor($r('sys.color.font_primary'))
        : ColorMetrics.resourceColor(Palette.fontSecondary);
    } catch (error) {
      console.warn('AppSegmentButton.itemFontColor failed');
      return ColorMetrics.rgba(128, 128, 128);
    }
  }

  /** 选中项字色：材质档不反色，两档都按设计稿写死。 */
  private itemSelectedFontColor(): ColorMetrics {
    try {
      return ColorMetrics.resourceColor(Palette.brand);
    } catch (error) {
      console.warn('AppSegmentButton.itemSelectedFontColor failed');
      return ColorMetrics.rgba(128, 128, 128);
    }
  }

  /** 选中项底色：两档都按设计稿写死，留空会掉回系统蓝药丸。 */
  private itemSelectedBackgroundColor(): ColorMetrics {
    try {
      return ColorMetrics.resourceColor(Palette.segOn);
    } catch (error) {
      console.warn('AppSegmentButton.itemSelectedBackgroundColor failed');
      return ColorMetrics.rgba(0, 0, 0, 0);
    }
  }

  /** 背板兜底：材质模式不再设背景色，避免盖住材质。 */
  private buttonBackgroundColor(material: boolean): ColorMetrics | undefined {
    try {
      return material ? undefined : ColorMetrics.resourceColor(Palette.cardSunken);
    } catch (error) {
      console.warn('AppSegmentButton.buttonBackgroundColor failed');
      return undefined;
    }
  }

  private tight(): boolean {
    return this.config.dense === true || this.config.compact === true;
  }

  private fontSizeForItems(): number {
    return this.tight() ? Font.caption : Font.segment;
  }

  private horizontalPadding(): number {
    return this.config.compact === true ? Space.s4 : Space.s12;
  }

  private itemFontSize(): LengthMetrics {
    return LengthMetrics.fp(this.fontSizeForItems());
  }

  private itemFontWeight(): FontWeight {
    return this.tight() ? FontWeight.Bold : FontWeight.Medium;
  }

  private itemMinHeight(): LengthMetrics | undefined {
    return this.tight() ? LengthMetrics.vp(
      ResponsiveLayout.segmentItemHeight(true, SCREEN_INSETS.fontScale)) : undefined;
  }

  private itemPadding(): LocalizedPadding | undefined {
    if (!this.tight()) { return undefined; }
    return { start: LengthMetrics.vp(this.horizontalPadding()), end: LengthMetrics.vp(this.horizontalPadding()),
      top: LengthMetrics.vp(Space.s4), bottom: LengthMetrics.vp(Space.s4) };
  }

  private itemSpace(): LengthMetrics | undefined {
    return this.tight() ? LengthMetrics.vp(Space.s2) : undefined;
  }

  private buttonMinHeight(): LengthMetrics | undefined {
    return this.tight() ? LengthMetrics.vp(
      ResponsiveLayout.segmentItemHeight(true, SCREEN_INSETS.fontScale) + Space.s4) : undefined;
  }

  private buttonPadding(): LengthMetrics | undefined {
    return this.tight() ? LengthMetrics.vp(Space.s2) : undefined;
  }

  private buttonRadius(): LengthMetrics {
    return LengthMetrics.vp(this.config.radius ?? Radius.full);
  }

  private selectOptions(): SelectOption[] {
    return this.labels.map((label: string): SelectOption => { return { value: label }; });
  }

  @Builder
  private nativeSegment() {
      CapsuleSegmentButtonV2({
        items: this.items(),
        selectedIndex: this.selectedIndex,
        $selectedIndex: (index: number): void => {
          this.onSelectedIndexChange(index);
        },
        itemFontColor: this.itemFontColor(this.materialMode()),
        itemSelectedFontColor: this.itemSelectedFontColor(),
        itemFontSize: this.itemFontSize(),
        itemSelectedFontSize: this.itemFontSize(),
        itemFontWeight: this.itemFontWeight(),
        itemSelectedFontWeight: this.itemFontWeight(),
        itemMinHeight: this.itemMinHeight(),
        itemPadding: this.itemPadding(),
        itemSpace: this.itemSpace(),
        itemSelectedBackgroundColor: this.itemSelectedBackgroundColor(),
        buttonBackgroundColor: this.buttonBackgroundColor(this.materialMode()),
        buttonMinHeight: this.buttonMinHeight(),
        buttonPadding: this.buttonPadding(),
        buttonBorderRadius: this.buttonRadius(),
        backgroundSystemMaterial: MaterialController.segmentMaterial(this.materialMode())
      })
  }

  build() {
    Column() {
      if (this.measuredWidth > 0
        && segmentCapsuleWidth(this.labels, this.fontSizeForItems(), this.horizontalPadding()) > this.measuredWidth + 1) {
        // Native segments own their horizontal pan gesture. Reuse the project's native Select
        // when labels cannot fit, instead of placing unreachable items in a competing Scroll.
        SettingSelect({ options: this.selectOptions(), selectedIndex: this.selectedIndex,
          label: this.labels[this.selectedIndex] ?? '',
          onPick: (index: number): void => { this.onSelectedIndexChange(index); } })
      } else {
        this.nativeSegment()
      }
    }
    .width(this.config.width ?? '100%')
    .constraintSize({ maxWidth: '100%' })
    .alignItems(HorizontalAlign.Start)
    .onAreaChange((_previous: Area, next: Area): void => { this.measuredWidth = Number(next.width); })
  }
}
