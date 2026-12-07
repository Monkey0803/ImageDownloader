import { HdsShellPlan } from './HdsShellPolicy';
import { SCREEN_INSETS, ScreenMetrics } from '../theme/Metrics';
import { Layout, Space } from '../theme/Tokens';
import { TAB_DISCOVER, TAB_LIBRARY, TAB_SETTINGS, TAB_TASKS } from '../model/Navigation';

/**
 * 壳层几何的输入快照。
 *
 * 函数只依赖这里的数字，不直接读窗口 / 字体缩放，宿主测试可以传一份固定快照验证边界；
 * 页面在运行时用 `shellMetrics()` 取当前值，窗口、字号或安全区变化后下一次调用自然是新值。
 */
export interface ShellMetrics {
  hdsMainTitleHeight: number;
  addressBarHeight: number;
  titlePad: number;
  libraryHeaderHeight: number;
  libraryStickyHeight: number;
  tasksFilterHeight: number;
  rootTitleHeight: number;
  tbGap: number;
  navHeight: number;
  windowHeight: number;
  sideInset: number;
  safeTop: number;
  safeBottom: number;
  safeLeft: number;
  safeRight: number;
}

/** 读取当前窗口的壳层几何；不缓存，避免旋转、分屏或字号变化后拿到旧值。 */
export function shellMetrics(): ShellMetrics {
  return {
    hdsMainTitleHeight: ScreenMetrics.hdsMainTitleHeight(),
    addressBarHeight: ScreenMetrics.addressBarHeight(),
    titlePad: Layout.tbTitlePad,
    libraryHeaderHeight: ScreenMetrics.libraryHeaderHeight(),
    libraryStickyHeight: ScreenMetrics.libraryStickyHeight(),
    tasksFilterHeight: ScreenMetrics.tasksFilterHeight(),
    rootTitleHeight: ScreenMetrics.rootTitleHeight(false),
    tbGap: Layout.tbGap,
    navHeight: ScreenMetrics.navHeight(),
    windowHeight: ScreenMetrics.height(),
    sideInset: Math.max(ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
      ScreenMetrics.sideInset(SCREEN_INSETS.safeRight)),
    safeTop: SCREEN_INSETS.safeTop,
    safeBottom: SCREEN_INSETS.safeBottom,
    safeLeft: SCREEN_INSETS.safeLeft,
    safeRight: SCREEN_INSETS.safeRight
  };
}

/** 图库滚动出分组时，标题栏 bottomBuilder 需要额外让出的高度。 */
export function shellLibraryStickyExtra(metrics: ShellMetrics, stickyGroupLength: number,
  selecting: boolean): number {
  return stickyGroupLength > 0 && !selecting ? Space.s8 + metrics.libraryStickyHeight : 0;
}

/** 根页标题槽的总高度；发现页是地址胶囊，图库还要叠加分段与吸顶分组。 */
export function shellRootHeaderHeight(metrics: ShellMetrics, tab: number, stickyExtra: number): number {
  if (tab === TAB_DISCOVER) {
    return metrics.addressBarHeight + metrics.titlePad * 2;
  }
  if (tab === TAB_TASKS) {
    return metrics.hdsMainTitleHeight + Space.s8 + metrics.tasksFilterHeight;
  }
  if (tab === TAB_LIBRARY) {
    return metrics.hdsMainTitleHeight + metrics.libraryHeaderHeight + Space.s8 + stickyExtra;
  }
  return metrics.rootTitleHeight;
}

/** List / WaterFlow 的滚动原点为负 contentStartOffset；Scroll 的原点是 0。 */
export function shellRootScrollStart(metrics: ShellMetrics, tab: number): number {
  if (tab === TAB_TASKS) {
    return -(metrics.safeTop + metrics.hdsMainTitleHeight + Space.s8 + metrics.tasksFilterHeight
      + metrics.tbGap);
  }
  if (tab === TAB_LIBRARY) {
    return -(metrics.safeTop + metrics.rootTitleHeight + metrics.tbGap
      + metrics.libraryHeaderHeight + metrics.tbGap);
  }
  return 0;
}

/** 常驻提示离屏幕顶部的距离：挂在标题栏下方，随当前页签的表头高度变。 */
export function shellNoticeTopInset(metrics: ShellMetrics, tab: number, stickyExtra: number): number {
  if (tab === TAB_LIBRARY) {
    return metrics.safeTop + metrics.rootTitleHeight + metrics.tbGap
      + metrics.libraryHeaderHeight + metrics.tbGap + stickyExtra + Space.s8;
  }
  if (tab === TAB_DISCOVER) {
    return metrics.safeTop + metrics.addressBarHeight + metrics.titlePad * 2 + metrics.tbGap + Space.s8;
  }
  if (tab === TAB_SETTINGS) {
    return metrics.safeTop + metrics.hdsMainTitleHeight + Space.s8;
  }
  return metrics.safeTop + metrics.hdsMainTitleHeight + Space.s8 + metrics.tasksFilterHeight
    + metrics.tbGap + Space.s8;
}

/** 按钮底部位于 HdsTabs 页签栏顶部再往上 12vp，与胶囊玻璃边缘留出呼吸空间。 */
export function shellToTopBottomInset(metrics: ShellMetrics, plan: HdsShellPlan): number {
  return plan.bottomMargin + metrics.navHeight + Space.s12;
}

/**
 * 返回顶部按钮与标题栏、图片网格共用内容页边距（已含侧边安全区与额外 8vp）。
 *
 * 任务页与图库页共用 `ShellOverlays` 中的同一颗按钮，发现结果页也走这里，
 * 因此三处不会出现「内容 16/24、按钮 12」的两套口径。
 */
export function shellToTopSideInset(metrics: ShellMetrics): number {
  return metrics.sideInset;
}

/** 浏览记录 / 书签面板的高度：随条目增长，但不超过窗口的 60%。 */
export function shellBrowserSheetHeight(metrics: ShellMetrics, entryCount: number): number {
  return Math.min(metrics.windowHeight * 0.6,
    Math.max(200, 150 + entryCount * 64 + metrics.safeBottom));
}

/** 系统弹窗层比防窥 / 应用锁遮罩更高，这些状态只能由页面自己收起提示。 */
export function shellNoticeHidden(pageVisible: boolean, peeking: boolean, lockReady: boolean,
  locked: boolean): boolean {
  return !pageVisible || peeking || !lockReady || locked;
}

/** 任务页或发现结果页把提示内嵌在页面里，此时不再打开系统弹窗。 */
export function shellNoticeInline(tab: number, browserOpen: boolean, action: string, text: string): boolean {
  return (tab === TAB_TASKS || (tab === TAB_DISCOVER && !browserOpen))
    && action === 'library' && text.length > 0;
}

/** 当前页签自己的「滚远了没有」；发现页只在结果态显示返回顶部。 */
export function shellTopVisible(tab: number, browserOpen: boolean, tasksScrolled: boolean,
  libraryScrolled: boolean, discoverScrolled: boolean): boolean {
  if (tab === TAB_TASKS) {
    return tasksScrolled;
  }
  if (tab === TAB_LIBRARY) {
    return libraryScrolled;
  }
  return tab === TAB_DISCOVER && !browserOpen && discoverScrolled;
}
