import { display } from '@kit.ArkUI';
import { Control, Font, Layout, Space } from './Tokens';
import { ResponsiveLayout } from '../util/ResponsiveLayout';
import { safeArea, SafeAreaController } from '../service/SafeAreaController';

/**
 * 页面几何：安全区 + 标题栏 / 页签栏 / 滚动阈值。
 *
 * 原先这四五个加法散在 Index 里（topInset / tabBarSpace / bottomInset / topThreshold），
 * 每个页面自己拼一遍内边距，改一处要同时改四处 padding。现在统一成静态方法：
 * 输入只有「安全区高度 + 这个页面要预留多少额外空间」，输出是可直接填进 `padding` 的数字。
 *
 * 页面高度优先读取窗口当前值，旋转或分屏时随控制器更新；窗口尚未绑定时回退到屏幕高度。
 */
export class ScreenMetrics {
  /** 窗口尚未绑定时，默认屏幕高度（vp）只读取并缓存一次。 */
  private static cachedHeight: number = 0;
  /** 窗口尚未绑定时，默认屏幕宽度（vp）只读取并缓存一次。 */
  private static cachedWidth: number = 0;

  static height(): number {
    if (safeArea.windowHeightVp > 0) { return safeArea.windowHeightVp; }
    if (ScreenMetrics.cachedHeight <= 0) {
      try {
        const info: display.Display = display.getDefaultDisplaySync();
        ScreenMetrics.cachedHeight = info.height / info.densityPixels;
      } catch (error) {
        console.warn('Metrics.height failed');
        return 0;
      }
    }
    return ScreenMetrics.cachedHeight;
  }

  /**
   * 窗口当前宽度（vp）。
   *
   * 定宽浮层（例如顶部提示弹窗）要用它算宽度：弹窗容器在部分窗口形态下是「随内容宽」，
   * 百分比会退化成 auto。
   */
  static width(): number {
    if (safeArea.windowWidthVp > 0) { return safeArea.windowWidthVp; }
    if (ScreenMetrics.cachedWidth <= 0) {
      try {
        const info: display.Display = display.getDefaultDisplaySync();
        ScreenMetrics.cachedWidth = info.width / info.densityPixels;
      } catch (error) {
        console.warn('Metrics.width failed');
        return 0;
      }
    }
    return ScreenMetrics.cachedWidth;
  }

  /**
   * 滚动内容的上内边距。
   *
   * `tall` 指的是「标题栏是二层」的页面（发现 / 任务 / 图库），它们的标题占位更高，
   * 设置页是一层。数值都来自 design tokens，不在页面里写死。
   */
  static topInset(safeTop: number, tall: boolean): number {
    return safeTop + ScreenMetrics.rootTitleHeight(tall) + Layout.tbGap;
  }

  /** HDS 56vp 主槽已覆盖旧设置标题48vp+间距8vp，正文不再重复追加间距。 */
  static topInsetForSettings(safeTop: number): number {
    return safeTop + ScreenMetrics.hdsMainTitleHeight();
  }

  /**
   * 发现页的上内边距：标题栏里挂的是地址胶囊（`Layout.tbAddressBar`），
   * 不是「标题 + 副标题」那一层，所以不能沿用 tbLayerSecondary 的 67。
   *
   * 标题栏是覆盖在内容之上的浮层，胶囊高度与标题栏自身留白一旦和页面占位对不上，
   * 紧贴胶囊下方的第一个内容（工具栏、扩张状态文字）就会被压进标题栏覆盖区。
   */
  static topInsetForDiscover(safeTop: number): number {
    return safeTop + ScreenMetrics.addressBarHeight() + Layout.tbTitlePad * 2 + Layout.tbGap;
  }

  /**
   * 仍依赖系统窗口安全区避让的目的地（如结果页）的正文起点。
   *
   * 设置二级页已改为与设置首页一致：目的地自身 `ignoreLayoutSafeArea`，正文改用
   * `topInsetForSettings(safeTop)` 自己让出状态栏，不再走这里。
   */
  static topInsetForDestination(): number {
    return ScreenMetrics.hdsMainTitleHeight() + Layout.tbGap;
  }

  /**
   * 标题栏里还挂了一层自定义控件（图库页的分段 + 搜索）时的上内边距。
   *
   * 标题栏是覆盖在内容之上的浮层，多出来的这段高度不会自动把滚动内容推下去，
   * 只能由页面的 `contentStartOffset` 让出来。
   */
  static topInsetWithHeader(safeTop: number, header: number): number {
    return ScreenMetrics.topInset(safeTop, false) + header + Layout.tbGap;
  }

  /** 浮动页签栏连安全区一共占掉多少高度。 */
  static tabBarSpace(safeBottom: number): number {
    return SafeAreaController.contentBottom(ScreenMetrics.navHeight() + Layout.tabBarTopPad, safeBottom);
  }

  /**
   * 滚动内容的下内边距：页签栏 + 一个间距 + 这个页面自己的额外预留
   * （发现页要再让开选择条与握姿胶囊）。
   */
  static bottomInset(safeBottom: number, extra: number): number {
    return ScreenMetrics.tabBarSpace(safeBottom) + Space.s8 + extra;
  }

  /** 结果页的 HDS 工具栏占用正文高度；隐藏时由正文自行避让底部安全区。 */
  static resultsBottomInset(safeBottom: number, toolbarVisible: boolean, gripVisible: boolean): number {
    return (toolbarVisible ? 0 : safeBottom) + Space.s12
      + (gripVisible ? 28 + Space.s12 : 0);
  }

  /** HDS MINI 主标题区域由系统固定为 56vp；附加内容单独放 bottomBuilder。 */
  static hdsMainTitleHeight(): number { return 56; }

  static rootInlineCaption(): boolean {
    return ResponsiveLayout.scaledLine(Font.titleLine, safeArea.fontScale) + Space.s2
      + ResponsiveLayout.scaledLine(Font.subtitleLine, safeArea.fontScale) <= ScreenMetrics.hdsMainTitleHeight();
  }

  static rootTitleHeight(withCaption: boolean): number {
    return ScreenMetrics.hdsMainTitleHeight() + (withCaption && !ScreenMetrics.rootInlineCaption()
      ? ResponsiveLayout.scaledLine(Font.subtitleLine, safeArea.fontScale) + Space.s8 : 0);
  }

  /** 任务状态分段行与图库分段行共用同一分段外框几何。 */
  static tasksFilterHeight(): number {
    return ScreenMetrics.libraryControlsHeight();
  }

  static tasksHeaderHeight(): number {
    return ScreenMetrics.hdsMainTitleHeight() + Space.s8 + ScreenMetrics.tasksFilterHeight();
  }

  static topInsetForTasks(safeTop: number): number {
    return safeTop + ScreenMetrics.tasksHeaderHeight() + Layout.tbGap;
  }

  static titleHeight(tall: boolean): number {
    return ResponsiveLayout.titleHeight(tall, safeArea.fontScale);
  }

  static addressBarHeight(): number {
    return Math.max(Layout.tbAddressBar, ScreenMetrics.searchHeight());
  }

  static fieldHeight(): number {
    return ResponsiveLayout.fieldHeight(safeArea.fontScale);
  }

  static searchHeight(): number {
    return ResponsiveLayout.searchHeight(safeArea.fontScale);
  }

  static settingSelectHeight(): number {
    return ResponsiveLayout.settingSelectHeight(safeArea.fontScale);
  }

  static navHeight(): number {
    return ResponsiveLayout.navHeight(safeArea.fontScale);
  }

  static overlayTopInset(): number {
    return Math.max(safeArea.safeTop, safeArea.captionTop) + Space.s12;
  }

  static libraryHeaderHeight(): number {
    // 搜索已移入 HDS 主标题槽；这里只预留主标题之下到分段行结束的高度。
    return Space.s8 + ScreenMetrics.libraryControlsHeight();
  }

  static libraryControlsHeight(): number {
    // 图标按钮已移到主标题行，分段行只按分段外框与窄屏 Select 兜底高度计算。
    return Math.max(ScreenMetrics.settingSelectHeight(),
      ResponsiveLayout.segmentItemHeight(true, safeArea.fontScale) + Space.s4);
  }

  /** 图库吸顶分组行高度：单行分组标题，随系统字号缩放。 */
  static libraryStickyHeight(): number {
    return ResponsiveLayout.scaledLine(Font.captionLine, safeArea.fontScale);
  }

  static sideInset(safeSide: number): number {
    return Math.max(ResponsiveLayout.pagePadding(ScreenMetrics.width()), safeSide + Space.s8);
  }

  static overlayWidth(maximum: number = Control.sheetMax): number {
    return ResponsiveLayout.overlayWidth(ScreenMetrics.width(), safeArea.safeLeft, safeArea.safeRight, maximum);
  }

  static sheetHeight(): number {
    return ResponsiveLayout.sheetHeight(ScreenMetrics.height(), safeArea.safeTop,
      safeArea.safeBottom, safeArea.keyboardHeight);
  }

  static tabBarWidth(): number {
    return ResponsiveLayout.tabBarWidth(ScreenMetrics.width(), safeArea.safeLeft, safeArea.safeRight, safeArea.fontScale);
  }

  static tabSideMargin(): number {
    return ResponsiveLayout.tabSideMargin(ScreenMetrics.width(), safeArea.safeLeft, safeArea.safeRight, safeArea.fontScale);
  }

  /**
   * 「返回顶部」按钮浮出来的滚动阈值。
   *
   * 取半屏：再少一点的话，只是滑一下也会冒出来，反而挡视线；半屏时「上面还有东西没看完」
   * 已经是很确定的判断了。
   */
  static scrollThreshold(): number {
    return ScreenMetrics.height() * 0.5;
  }
}

/**
 * 安全区与键盘高度的全局单例（**V2 写法**）。
 *
 * V1 的做法是 `AppStorage` + `@StorageProp`，让七个组件各自订阅这份全局状态。
 * 但 `@StorageProp` 在 V2 里是**非法**的 —— 实测报 10905339：
 * `The '@StorageProp' decorator can only be used in a 'struct' decorated with '@Component'.`
 * V2 的等价做法是 `SafeAreaController` 的 `@ObservedV2` 单例：窗口监听由 service 持有，
 * 组件在 build 里读 `@Trace` 字段就会自动订阅、自动刷新，不需要层层透传。
 *
 * 保留 `SCREEN_INSETS` 别名给现有页面；它与 `safeArea` 是同一个实例。
 */
/** Compatibility alias for existing pages; the service owns the single live instance. */
export const SCREEN_INSETS: SafeAreaController = safeArea;
