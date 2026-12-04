import { LengthMetrics } from '@kit.ArkUI';
import { BottomBuilderShowType, HdsNavigation, HdsNavigationTitleBarOptions,
  HdsNavigationTitleMode } from '@kit.UIDesignKit';
import { PREVIEW_LIFECYCLE } from '../../model/PreviewLifecycle';
import { PictureItem } from '../../model/Models';
import { ROUTE_BATCH_PAGE, ROUTE_BATCH_PREVIEW, ROUTE_DISCOVER_PREVIEW, ROUTE_EDITOR,
  ROUTE_RESULTS, ROUTE_VIEWER, TAB_DISCOVER, TAB_LIBRARY, TAB_TASKS,
  settingsRouteTitle } from '../../model/Navigation';
import { appLock } from '../../service/AppLockService';
import { ShellViewModel } from '../../viewmodel/ShellViewModel';
import { Palette } from '../../theme/Tokens';
import { SCREEN_INSETS, ScreenMetrics } from '../../theme/Metrics';
import { AppLockVeil } from '../AppLockVeil';
import { LibraryTitleBar } from '../LibraryTitleBar';
import { TasksTitleBar } from '../TasksTitleBar';
import { PersistentNotice } from '../Widgets';
import { RootMainTitle } from './RootTitles';
import { ShellTabs } from './ShellTabs';
import { ShellOverlays } from './ShellOverlays';
import { shellTitleFallbackBlur, shellTitleStyle } from './ShellStyle';
import { BatchPageDestination, BatchPreviewDestination, DiscoverPreviewDestination,
  EditorDestination, ResultsDestination, SettingsRouteDestination,
  ViewerDestination } from './ShellDestinations';

/**
 * 应用外壳的 HDS 导航与根级浮层。
 *
 * 这里只负责把 ShellViewModel 的状态映射为 `HdsNavigation` / `HdsTabs` / 目的地；
 * 业务方法、订阅与路由动作都在 ShellViewModel。Index 只持有 ShellViewModel 并转发页面生命周期。
 */
@ComponentV2
export struct ShellRoot {
  @Require @Param shell: ShellViewModel;

  aboutToAppear(): void {
    this.shell.attach(this.getUIContext(), (): void => { this.noticeCard() });
  }

  aboutToDisappear(): void {
    this.shell.dispose();
  }

  /** 弹窗内容；表面（底色 / 圆角 / 阴影 / 沉浸光感材质）由弹窗容器渲染。 */
  @Builder
  private noticeCard() {
    PersistentNotice({ text: this.shell.notice.text, actionLabel: this.shell.notice.label(),
      cardWidth: this.shell.notice.cardWidth,
      onAction: (): void => { this.shell.takeNoticeAction(); },
      onDismiss: (): void => { this.shell.notice.dismiss(); } })
  }

  /** 图库附加控件放在 HDS bottomBuilder，与主标题共享系统材质区域。 */
  @Builder
  private libraryTitleContent() {
    LibraryTitleBar({ library: this.shell.library, settings: this.shell.settings })
  }

  @Builder
  private rootMainContent() {
    RootMainTitle({ tab: this.shell.currentTab, peeking: this.shell.device.peeking,
      library: this.shell.library, settings: this.shell.settings })
  }

  private rootTitleOptions(): HdsNavigationTitleBarOptions {
    return {
      // 普通窗口已把 HDS 标题放在状态栏下；不再追加窗口全屏方案的 safeTop。
      avoidLayoutSafeArea: false, enableComponentSafeArea: false,
      padding: { start: LengthMetrics.vp(ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft)),
        end: LengthMetrics.vp(ScreenMetrics.sideInset(SCREEN_INSETS.safeRight)) },
      style: shellTitleStyle(this.shell.shellPlan(), this.shell.settings, this.shell.device.peeking,
        true, this.shell.rootScrollStart()),
      content: {
        stackBuilder: (): void => { this.rootMainContent(); },
        bottomBuilder: { builder: (): void => { this.rootBottomContent(); },
          height: Math.max(0, this.shell.rootHeaderHeight() - ScreenMetrics.hdsMainTitleHeight()),
          showType: BottomBuilderShowType.DIRECTLY_SHOW }
      }
    };
  }

  @Builder
  private rootBottomContent() {
    Column() {
      if (!this.shell.device.peeking && this.shell.currentTab === TAB_LIBRARY) {
        this.libraryTitleContent()
      }
    }.width('100%').height(Math.max(0, this.shell.rootHeaderHeight() - ScreenMetrics.hdsMainTitleHeight()))
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Start)
      // HDS 背景负责滚动后的玻璃背板；静止时保持透明，让内容区没有玻璃。
      .backgroundColor(this.shell.shellPlan().wantsTitleGlass && !this.shell.device.peeking
        ? Color.Transparent : Palette.bg)
  }

  @Builder
  private pageMap(name: string) {
    if (settingsRouteTitle(name).length > 0) {
      SettingsRouteDestination({ settings: this.shell.settings, device: this.shell.device,
        tasks: this.shell.tasks, scroller: this.shell.settingsDetailScroller, category: name,
        plan: this.shell.shellPlan(), peeking: this.shell.device.peeking,
        onClose: (): void => { this.shell.popRoute(); } })
    } else if (name === ROUTE_BATCH_PREVIEW) {
      BatchPreviewDestination({ picture: this.shell.batchPreviewPicture,
        referer: this.shell.batchPreviewReferer,
        onClose: (): void => { this.shell.popRoute(); } })
    } else if (name === ROUTE_RESULTS) {
      ResultsDestination({ discover: this.shell.discover, device: this.shell.device,
        settings: this.shell.settings, plan: this.shell.shellPlan(),
        peeking: this.shell.device.peeking, filtersOpen: this.shell.resultsFiltersOpen,
        currentDestination: this.shell.currentDestination,
        onFiltersDismiss: (): void => { this.shell.setResultsFiltersOpen(false); },
        onOpenFilters: (): void => { this.shell.setResultsFiltersOpen(true); },
        onOpenPreview: (uid: string): void => { this.shell.openDiscoverPreview(uid); },
        onOpenQuickPreview: (uid: string): void => { this.shell.openQuickDiscoverPreview(uid); },
        onShowBrowser: (): void => { this.shell.showBrowser(); } })
    } else if (name === ROUTE_DISCOVER_PREVIEW) {
      DiscoverPreviewDestination({ discover: this.shell.discover, device: this.shell.device,
        panels: this.shell.previewPanels,
        foreground: PREVIEW_LIFECYCLE.foreground
          && this.shell.currentDestination === ROUTE_DISCOVER_PREVIEW,
        ids: this.shell.previewIds, startId: this.shell.previewStartId,
        currentDestination: this.shell.currentDestination, peeking: this.shell.device.peeking,
        onClose: (): void => { this.shell.closeDiscoverPreview(); },
        onEdit: (id: string): void => { this.shell.openImageEditor(id); },
        onSourcePage: (): void => { this.shell.showBrowser(); this.shell.discover.resumeBrowser(); } })
    } else if (name === ROUTE_VIEWER) {
      ViewerDestination({ request: this.shell.viewerRequest,
        active: this.shell.currentDestination === ROUTE_VIEWER && PREVIEW_LIFECYCLE.foreground,
        onBindBack: (handler: () => boolean): void => { this.shell.bindViewerBack(handler); },
        onClose: (): void => { this.shell.popRoute(); },
        onEdit: (id: string): void => { this.shell.openImageEditor(id); } })
    } else if (name === ROUTE_EDITOR) {
      EditorDestination({ editorId: this.shell.editorId,
        onBindBack: (handler: () => boolean): void => { this.shell.bindEditorBack(handler); },
        onClose: (): void => { this.shell.popRoute(); } })
    } else if (name === ROUTE_BATCH_PAGE) {
      BatchPageDestination({ discover: this.shell.discover, device: this.shell.device,
        settings: this.shell.settings, plan: this.shell.shellPlan(),
        peeking: this.shell.device.peeking,
        active: this.shell.currentDestination === ROUTE_BATCH_PAGE,
        onOpenPreview: (picture: PictureItem, referer: string): void => {
          this.shell.openBatchPreview(picture, referer);
        } })
    }
  }

  build() {
    Stack() {
      HdsNavigation(this.shell.stack) {
        Stack({ alignContent: Alignment.Bottom }) {
          ShellTabs({ shell: this.shell })
          ShellOverlays({ shell: this.shell })
        }
        .width('100%').height('100%').backgroundColor(Palette.bg)
      }
      .navDestination(this.pageMap)
      .mode(NavigationMode.Stack)
      .titleMode(HdsNavigationTitleMode.MINI)
      .titleBar(this.rootTitleOptions())
      .bindToScrollable(this.shell.rootScrollers())
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
      .hideBackButton(true)
      .hideTitleBar(this.shell.previewOpen || this.shell.currentTab === TAB_DISCOVER)
      .width('100%').height('100%')
      // 与 HDS 标题同位，覆盖原生标题的触摸层；只在根任务页显示。
      if (this.shell.currentTab === TAB_TASKS && this.shell.currentDestination.length === 0
        && !this.shell.previewOpen && !this.shell.device.peeking) {
        Column() {
          TasksTitleBar({ tasks: this.shell.tasks, settings: this.shell.settings })
        }
        .width('100%')
        .height(ScreenMetrics.hdsMainTitleHeight())
        .alignItems(HorizontalAlign.Start)
        .position({ x: 0, y: 0 })
        .backgroundBlurStyle(shellTitleFallbackBlur(this.shell.shellPlan(), this.shell.device.peeking))
      }
      if (!appLock.ready || appLock.locked) { AppLockVeil() }
    }
    .width('100%').height('100%').backgroundColor(Palette.bg)
  }
}
