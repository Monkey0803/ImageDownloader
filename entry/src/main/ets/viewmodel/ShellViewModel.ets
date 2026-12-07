import { common } from '@kit.AbilityKit';
import { hdsMaterial, HdsTabsController } from '@kit.UIDesignKit';
import { DownloadItem, PictureItem } from '../model/Models';
import { BatchPreviewRequest } from '../model/BatchPreviewRequest';
import { PREVIEW_LIFECYCLE } from '../model/PreviewLifecycle';
import { PreviewOverlayState } from '../model/PreviewOverlayState';
import { ROUTE_BATCH_PAGE, ROUTE_BATCH_PREVIEW, ROUTE_DISCOVER_PREVIEW, ROUTE_EDITOR,
  ROUTE_RESULTS, ROUTE_VIEWER, TAB_DISCOVER, TAB_LIBRARY, TAB_SETTINGS, TAB_TASKS,
  settingsRouteTitle } from '../model/Navigation';
import { DownloadStore, StoreNotice } from '../service/DownloadStore';
import { LIBRARY_CATALOG } from '../service/LibraryCatalog';
import { UiPort } from '../service/UiPort';
import { ShareInbox } from '../service/ShareInbox';
import { WidgetLaunch } from '../service/WidgetLaunch';
import { ThumbnailImages } from '../service/ThumbnailImages';
import { appLock, AppLockService } from '../service/AppLockService';
import { MaterialController } from '../service/MaterialController';
import { DiscoverViewModel } from './DiscoverViewModel';
import { DeviceViewModel } from './DeviceViewModel';
import { LibraryViewModel } from './LibraryViewModel';
import { SettingsViewModel } from './SettingsViewModel';
import { TasksViewModel } from './TasksViewModel';
import { ViewerRequest } from './ViewerViewModel';
import { NoticeDialogLatch } from '../util/NoticeDialog';
import { ToastLatch } from '../util/Toast';
import { HdsShellPlan, hdsShellPlan } from '../util/HdsShellPolicy';
import { shellBrowserSheetHeight, shellLibraryStickyExtra, shellMetrics, shellNoticeHidden,
  shellNoticeInline, shellNoticeTopInset, shellRootHeaderHeight, shellRootScrollStart,
  shellToTopBottomInset, shellToTopSideInset, shellTopVisible } from '../util/ShellGeometry';
import { SCREEN_INSETS, ScreenMetrics } from '../theme/Metrics';
import { SheetStyle } from '../theme/SheetStyle';
import { Palette } from '../theme/Tokens';

/**
 * 应用外壳的状态与行为。
 *
 * 原先这些都长在 `Index` 组件里：五个 ViewModel、Store/分享/Widget 订阅、导航栈、
 * 预览与编辑入口、提示闩和返回链。抽到这里后 Index 只保留组合根与页面生命周期转发；
 * `view/shell/ShellRoot` 负责 HDS 导航与浮层绘制。
 *
 * 约定：
 * - 不出现 `@Builder`，所有 UI 仍在 `view/shell`；
 * - 页面级生命周期由 Index 转发，`attach/dispose` 由常驻的 ShellRoot 调用；
 * - 可观察状态逐字段 `@Trace`，从未重赋值的对象（五个 ViewModel、提示闩、预览面板）保持普通字段。
 */
@ObservedV2
export class ShellViewModel {
  stack: NavPathStack = new NavPathStack();
  tabs: HdsTabsController = new HdsTabsController();
  tabsReady: boolean = false;
  settingsScroller: Scroller = new Scroller();
  settingsDetailScroller: Scroller = new Scroller();
  @Trace settingsRevision: number = 0;
  /** 页面是否在前台：图库预览页盖在上面时不要把这边的提示取走。 */
  @Trace pageVisible: boolean = true;
  notice: NoticeDialogLatch = new NoticeDialogLatch();
  toast: ToastLatch = new ToastLatch();
  @Trace discover: DiscoverViewModel = new DiscoverViewModel();
  tasks: TasksViewModel = new TasksViewModel();
  library: LibraryViewModel = new LibraryViewModel();
  settings: SettingsViewModel = new SettingsViewModel();
  @Trace device: DeviceViewModel = new DeviceViewModel();
  @Trace lockState: AppLockService = appLock;
  @Trace currentTab: number = TAB_DISCOVER;
  /** 浏览扫描是发现页首页；图片结果从“查看图片”进入。 */
  @Trace browserOpen: boolean = true;
  @Trace resultsFiltersOpen: boolean = false;
  @Trace previewIds: string[] = [];
  @Trace previewStartId: string = '';
  previewPanels: PreviewOverlayState = new PreviewOverlayState();
  @Trace previewOpen: boolean = false;
  @Trace currentDestination: string = '';
  @Trace viewerRequest: ViewerRequest = {};
  @Trace editorId: string = '';
  @Trace batchPreviewRequest: BatchPreviewRequest | undefined = undefined;
  private viewerBack: () => boolean = (): boolean => false;
  private editorBack: () => boolean = (): boolean => true;
  private ui: UIContext | undefined = undefined;
  private disposed: boolean = false;

  /** 商店回调必须是具名字段：注销时要传同一引用。 */
  private listener: (change?: string) => void = (change: string = 'content'): void => {
    this.storeChanged(change);
  };
  private catalogListener: () => void = (): void => { this.library.catalogChanged(); };
  private foregroundListener: (visible: boolean) => void = (visible: boolean): void => {
    if (!visible) { this.library.cancelAnalysis(); this.library.cancelSimilar(); }
  };
  private sharedLinkListener: () => void = (): void => { this.consumeSharedLink(); };
  private widgetLaunchListener: () => void = (): void => { this.consumeWidgetLaunch(); };

  /**
   * 由常驻的 ShellRoot 在 `aboutToAppear` 调用一次。
   *
   * `noticeBuilder` 是 ShellRoot 的 `@Builder` 包装；必须在 `DownloadStore.initialize`
   * 之前绑定，避免初始化期间攒下的常驻提示拿不到弹窗内容。
   */
  attach(ui: UIContext, noticeBuilder: () => void): void {
    if (this.disposed) { return; }
    this.ui = ui;
    const context: common.UIAbilityContext = this.hostContext();
    appLock.attach(context);
    this.toast.bind(ui, (): number => {
      if (this.currentTab === TAB_DISCOVER && !this.browserOpen) {
        return SCREEN_INSETS.safeBottom + (this.discover.selectedTotal > 0 ? 96 : 0);
      }
      return ScreenMetrics.tabBarSpace(SCREEN_INSETS.safeBottom)
        + (this.currentTab === TAB_LIBRARY && this.library.selecting ? 76 : 0);
    });
    this.notice.bind(ui, noticeBuilder, (): number => this.noticeTopInset(),
      (text: string): void => { this.say(text); });
    const port: UiPort = this.buildPort();
    this.discover.attach(port);
    this.tasks.attach(port);
    this.library.attach(port);
    this.settings.attach(port);
    this.device.attach(port);
    // 先挂听握姿和防窥，再初始化数据：initialize() 会按持久化的开关恢复订阅，订阅结果要能刷到界面。
    this.device.start();
    LIBRARY_CATALOG.subscribe(this.catalogListener);
    PREVIEW_LIFECYCLE.subscribe(this.foregroundListener);
    DownloadStore.initialize(context, this.listener);
    appLock.afterSettingsLoaded();
    this.storeChanged();
    this.settings.applyTheme();
    ShareInbox.subscribe(this.sharedLinkListener);
    WidgetLaunch.subscribe(this.widgetLaunchListener);
    this.consumeSharedLink();
    this.consumeWidgetLaunch();
  }

  show(): void {
    this.pageVisible = this.currentDestination !== ROUTE_VIEWER && this.currentDestination !== ROUTE_EDITOR;
    if (this.currentTab === TAB_LIBRARY) {
      this.library.refreshCatalog().catch((): void => this.say('图库整理信息读取失败，请重试'));
    }
    this.syncNoticeDialog();
    this.flushNotice();
    this.consumeSharedLink();
    this.consumeWidgetLaunch();
  }

  hide(): void {
    this.pageVisible = false;
    this.syncNoticeDialog();
    this.toast.cancel();
    this.library.stopTapShare();
    this.library.cancelScrollRestore();
    this.discover.browserPanel = '';
    this.discover.cancelScan(this.previewOpen);
    this.library.cancelAnalysis();
    this.library.cancelSimilar();
  }

  back(): boolean {
    if (!appLock.ready || appLock.locked) { return true; }
    // Entry 的返回回调优先于目的地回调：先按栈顶处理，不能让底下页面的弹层抢走事件。
    if (settingsRouteTitle(this.topRoute()).length > 0) { this.popRoute(); return true; }
    if (this.topRoute() === ROUTE_EDITOR) { return this.editorBack(); }
    if (this.topRoute() === ROUTE_VIEWER) {
      if (!this.viewerBack()) { this.popRoute(); }
      return true;
    }
    if (this.topRoute() === ROUTE_BATCH_PREVIEW) { this.popRoute(); return true; }
    if (this.topRoute() === ROUTE_DISCOVER_PREVIEW) {
      if (this.discover.reviewKind.length > 0) { this.discover.closeReview(); return true; }
      if (this.previewPanels.dismissTop()) { return true; }
      this.closeDiscoverPreview();
      return true;
    }
    if (this.topRoute() === ROUTE_BATCH_PAGE) {
      if (this.discover.reviewKind.length > 0) { this.discover.closeReview(); }
      else if (this.discover.batchHandling) { this.discover.finishBatchHandling(); }
      else if (this.discover.batchStage === 'review') { this.discover.cancelBatchReview(); }
      else { this.discover.setBatchPanel(false); }
      return true;
    }
    if (this.topRoute() === ROUTE_RESULTS) {
      if (this.discover.reviewKind.length > 0) { this.discover.closeReview(); }
      else if (this.resultsFiltersOpen) { this.resultsFiltersOpen = false; }
      else { this.showBrowser(); }
      return true;
    }
    if (this.currentTab === TAB_DISCOVER && this.discover.browserPanel.length > 0) {
      this.discover.browserPanel = '';
      return true;
    }
    if (this.library.renameId.length > 0) {
      this.library.cancelRename();
      return true;
    }
    return false;
  }

  dispose(): void {
    if (this.disposed) { return; }
    this.disposed = true;
    this.library.stopTapShare();
    this.library.cancelScrollRestore();
    this.discover.stopBatchPages();
    this.library.cancelAnalysis();
    this.library.cancelSimilar();
    this.closeDiscoverPreview();
    LIBRARY_CATALOG.unsubscribe(this.catalogListener);
    PREVIEW_LIFECYCLE.unsubscribe(this.foregroundListener);
    DownloadStore.unsubscribe(this.listener);
    ShareInbox.unsubscribe(this.sharedLinkListener);
    WidgetLaunch.unsubscribe(this.widgetLaunchListener);
    this.device.stop();
    this.discover.cancelScan();
    // 取消正在展示的提示，并挡住晚到的异步提示。
    this.notice.release();
    this.toast.release();
    this.ui = undefined;
  }

  @Monitor('browserOpen')
  browserModeChanged(monitor: IMonitor): void {
    this.syncNoticeDialog();
  }

  @Monitor('discover.batchOpen')
  batchRouteChanged(monitor: IMonitor): void {
    if (this.discover.batchOpen && !this.hasRoute(ROUTE_BATCH_PAGE)) {
      this.pushRoute(ROUTE_BATCH_PAGE);
    } else if (!this.discover.batchOpen && this.hasRoute(ROUTE_BATCH_PAGE)) {
      while (this.topRoute() !== ROUTE_BATCH_PAGE && this.stack.size() > 0) { this.popRoute(); }
      if (this.topRoute() === ROUTE_BATCH_PAGE) { this.popRoute(); }
    }
  }

  @Monitor('device.peeking')
  peekingChanged(monitor: IMonitor): void {
    if (this.device.peeking) {
      this.resultsFiltersOpen = false;
      this.toast.cancel();
      this.discover.closeReview();
    }
    // 系统弹窗层高过防窥遮罩，窥视时必须自己收起，否则提示文字会露在遮罩之上。
    this.syncNoticeDialog();
  }

  /** 应用锁遮罩同理：它盖不住系统弹窗，锁定/未就绪时要把提示收起来。 */
  @Monitor('lockState.locked')
  lockChanged(monitor: IMonitor): void {
    if (this.lockState.locked) {
      this.resultsFiltersOpen = false;
      this.discover.closeReview();
    }
    this.syncNoticeDialog();
  }

  topRoute(): string {
    const paths: string[] = this.stack.getAllPathName();
    return paths.length > 0 ? paths[paths.length - 1] : '';
  }

  hasRoute(name: string): boolean { return this.stack.getAllPathName().indexOf(name) >= 0; }

  pushRoute(name: string): void {
    if (name !== ROUTE_RESULTS) { this.resultsFiltersOpen = false; }
    if (this.topRoute() !== name) { this.stack.pushPath({ name: name }); }
    this.currentDestination = name;
    this.pageVisible = name !== ROUTE_VIEWER && name !== ROUTE_EDITOR;
  }

  popRoute(): void {
    const leaving: string = this.topRoute();
    if (leaving === ROUTE_RESULTS) { this.resultsFiltersOpen = false; }
    if (this.stack.size() > 0) { this.stack.pop(); }
    if (settingsRouteTitle(leaving).length > 0) { this.settingsRevision++; }
    if (leaving === ROUTE_BATCH_PREVIEW) { this.batchPreviewRequest = undefined; }
    if (leaving === ROUTE_DISCOVER_PREVIEW) {
      this.previewPanels.reset();
      this.previewOpen = false;
      this.discover.closeInspection();
      this.previewIds = [];
      this.previewStartId = '';
    }
    this.currentDestination = this.topRoute();
    this.pageVisible = this.currentDestination !== ROUTE_VIEWER && this.currentDestination !== ROUTE_EDITOR;
    this.browserOpen = this.hasRoute(ROUTE_RESULTS) ? false : true;
    this.syncNoticeDialog();
    if (this.pageVisible) { this.flushNotice(); }
  }

  showResults(): void {
    // 从地址栏进入结果页时先结束输入，避免新标题栏搜索继承焦点并自动弹键盘。
    this.clearFocus();
    this.discover.browserPanel = '';
    if (this.topRoute() === ROUTE_BATCH_PAGE) { this.popRoute(); }
    while (this.hasRoute(ROUTE_RESULTS) && this.topRoute() !== ROUTE_RESULTS) { this.popRoute(); }
    while (this.stack.size() > 0 && !this.hasRoute(ROUTE_RESULTS)) { this.popRoute(); }
    if (!this.hasRoute(ROUTE_RESULTS)) { this.pushRoute(ROUTE_RESULTS); }
    this.browserOpen = false;
  }

  showBrowser(): void {
    this.resultsFiltersOpen = false;
    this.discover.closeReview();
    while (this.stack.size() > 0) { this.popRoute(); }
    this.browserOpen = true;
  }

  /** 商店里的数据变了：把 ViewModel 拉回一致，再取一次攒下的提示。 */
  storeChanged(change: string = 'content'): void {
    if (change === 'settings') { this.settings.sync(); return; }
    if (change === 'notice') { this.flushNotice(); return; }
    if (change === 'progress') { this.tasks.syncProgress(); return; }
    this.discover.syncDownloads();
    this.discover.refreshLocalPreview();
    this.tasks.sync();
    this.library.sync();
    this.settings.sync();
    this.device.sync();
    this.flushNotice();
  }

  /**
   * 打开大图预览页。
   *
   * 预览进入同一个 HDS 导航栈，不能在根内容上另盖一层浮层：系统返回键应逐层返回。
   * 预览组件自己负责取记录、改名与文件操作，这里只把「看哪一条」「给不给改名」
   * 和**可以左右滑的那一批**传过去。
   */
  openViewer(item: DownloadItem, rename: boolean, siblings: string[], posterUri: string): void {
    if (this.previewOpen) { this.closeDiscoverPreview(); }
    // 先把自己标成「不在前台」再推页：转场中不能抢先取走商店提示。
    this.pageVisible = false;
    this.syncNoticeDialog();
    const retainedPoster: string = posterUri.length > 0 && ThumbnailImages.retain(posterUri) ? posterUri : '';
    this.viewerRequest = { id: item.id, rename: rename, ids: siblings,
      transitionId: rename ? item.id : '', posterUri: retainedPoster };
    try { this.pushRoute(ROUTE_VIEWER); }
    catch (error) {
      if (retainedPoster.length > 0) { ThumbnailImages.release(retainedPoster); }
      this.pageVisible = true;
      this.syncNoticeDialog();
      this.say('无法打开预览：' + String(error));
    }
  }

  openImageEditor(id: string): void {
    this.library.cancelAnalysis();
    this.library.cancelSimilar();
    this.pageVisible = false;
    this.syncNoticeDialog();
    this.editorId = id;
    try { this.pushRoute(ROUTE_EDITOR); }
    catch (error) {
      this.pageVisible = this.currentDestination !== ROUTE_VIEWER;
      this.syncNoticeDialog();
      this.say('无法打开编辑页：' + String(error));
    }
  }

  openDiscoverPreview(uid: string): void {
    const ids: string[] = this.discover.visiblePictures.map((item): string => item.uid);
    if (ids.indexOf(uid) < 0) { return; }
    this.previewPanels.reset();
    this.previewIds = ids;
    this.previewStartId = uid;
    this.previewOpen = true;
    this.pushRoute(ROUTE_DISCOVER_PREVIEW);
  }

  openQuickDiscoverPreview(uid: string): void {
    if (!this.discover.pictures.some((item): boolean => item.uid === uid)) { return; }
    this.previewPanels.reset();
    this.previewIds = [uid];
    this.previewStartId = uid;
    this.previewOpen = true;
    this.pushRoute(ROUTE_DISCOVER_PREVIEW);
  }

  closeDiscoverPreview(): void {
    if (!this.previewOpen) { return; }
    this.discover.closeReview();
    this.previewPanels.reset();
    this.previewOpen = false;
    this.discover.closeInspection();
    this.previewIds = [];
    this.previewStartId = '';
    if (this.topRoute() === ROUTE_DISCOVER_PREVIEW) { this.popRoute(); }
  }

  openBatchPreview(pictures: PictureItem[], startId: string, referer: string): void {
    // 预览期间不需要后台 Web 继续解析；先停止两路页面引擎，避免 ArkWeb 主线程任务
    // 与 4K 原图预览同时抢占主线程。返回后可在批量页重试被中断的来源。
    this.discover.stopBatchPages();
    const request: BatchPreviewRequest = new BatchPreviewRequest();
    request.pictures = pictures.slice();
    request.startId = startId;
    request.referer = referer;
    this.batchPreviewRequest = request;
    this.pushRoute(ROUTE_BATCH_PREVIEW);
  }

  bindViewerBack(handler: () => boolean): void { this.viewerBack = handler; }

  bindEditorBack(handler: () => boolean): void { this.editorBack = handler; }

  openSettingsRoute(route: string): void {
    this.settingsDetailScroller = new Scroller();
    this.pushRoute(route);
  }

  setResultsFiltersOpen(open: boolean): void { this.resultsFiltersOpen = open; }

  /** 商店里攒下的提示（投递失败之类）由当前可见的那一页负责弹一次。 */
  flushNotice(): void {
    if (!this.pageVisible) { return; }
    const notice: StoreNotice = DownloadStore.takeNotice();
    if (notice.text.length > 0) {
      if (notice.persistent) {
        // 先暂停宿主，避免任务页的成功提示短暂打开系统浮窗。
        this.notice.suspend();
        this.notice.present(notice.text, notice.action);
        this.syncNoticeDialog();
      } else { this.say(notice.text); }
    }
  }

  /** 弹一句提示；防窥遮罩显示时不泄露提示内容。 */
  say(text: string): void {
    if (!this.device.peeking) { this.toast.show(text); }
  }

  /** 「查看」= 收起提示并切到图库；其它提示没有后续动作。 */
  takeNoticeAction(): void {
    const action: string = this.notice.action;
    this.notice.dismiss();
    if (action === 'library') { this.selectTab(TAB_LIBRARY); }
  }

  noticeHidden(): boolean {
    return shellNoticeHidden(this.pageVisible, this.device.peeking, appLock.ready, appLock.locked);
  }

  inlineNotice(): boolean {
    return shellNoticeInline(this.currentTab, this.browserOpen, this.notice.action, this.notice.text);
  }

  syncNoticeDialog(): void {
    if (this.noticeHidden() || this.inlineNotice()) {
      this.notice.suspend();
    } else {
      this.notice.resume();
    }
  }

  noticeTopInset(): number {
    return shellNoticeTopInset(shellMetrics(), this.currentTab, this.libraryStickyExtra());
  }

  topVisible(): boolean {
    return shellTopVisible(this.currentTab, this.browserOpen, this.tasks.scrolled,
      this.library.scrolled, this.discover.scrolled);
  }

  scrollToTop(): void {
    if (this.currentTab === TAB_TASKS) {
      this.tasks.scrollToTop();
      return;
    }
    if (this.currentTab === TAB_LIBRARY) {
      this.library.scrollToTop();
      return;
    }
    if (this.currentTab === TAB_DISCOVER && !this.browserOpen) {
      this.discover.scrollToTop();
    }
  }

  toTopBottomInset(): number {
    return shellToTopBottomInset(shellMetrics(), this.shellPlan());
  }

  toTopSideInset(): number {
    return shellToTopSideInset(shellMetrics());
  }

  browserSheetHeight(): number {
    const count: number = this.discover.browserPanel === 'bookmarks'
      ? this.discover.bookmarks.length : this.discover.history.length;
    return shellBrowserSheetHeight(shellMetrics(), count);
  }

  selectTab(index: number, fromTabs: boolean = false): void {
    if (index < TAB_DISCOVER || index > TAB_SETTINGS) { return; }
    if (index !== this.currentTab && this.stack.size() > 0) {
      if (this.discover.batchOpen) { this.discover.setBatchPanel(false); }
      this.showBrowser();
    }
    if (this.currentTab !== index) {
      if (index !== TAB_DISCOVER) {
        this.discover.closeReview();
        this.discover.browserPanel = '';
        this.discover.cancelScan();
      }
      if (index !== TAB_LIBRARY) {
        this.library.cancelAnalysis();
        this.library.cancelSimilar();
        this.library.stopTapShare();
        this.library.cancelScrollRestore();
      }
      if (index !== TAB_TASKS) {
        this.tasks.endSearch();
      }
      this.currentTab = index;
      // 图库页表头更高：弹窗顶部距离要跟着换，否则旧框会压在分段/搜索框上。
      this.syncNoticeDialog();
      this.notice.relayout();
      if (index === TAB_LIBRARY) {
        this.library.refreshCatalog().catch((): void => this.say('图库整理信息读取失败，请重试'));
      }
      if (index === TAB_SETTINGS) {
        this.settings.sync();
      }
    }
    if (!fromTabs && this.tabsReady) { this.tabs.changeIndex(index); }
  }

  shellPlan(): HdsShellPlan {
    const supported: boolean = MaterialController.hdsParams(this.settings.materialType,
      this.settings.materialLevel, this.settings.lightEffect).materialType !== hdsMaterial.MaterialType.NONE;
    return hdsShellPlan(this.currentTab, this.browserOpen, this.settings.lightEffect,
      this.settings.materialType, supported, SCREEN_INSETS.safeBottom);
  }

  rootScrollers(): Scroller[] {
    if (this.currentTab === TAB_TASKS) { return [this.tasks.scrollController()]; }
    if (this.currentTab === TAB_LIBRARY) { return [this.library.scrollController()]; }
    return this.currentTab === TAB_SETTINGS ? [this.settingsScroller] : [];
  }

  rootScrollStart(): number {
    return shellRootScrollStart(shellMetrics(), this.currentTab);
  }

  libraryStickyExtra(): number {
    return shellLibraryStickyExtra(shellMetrics(), this.library.stickyGroup.length, this.library.selecting);
  }

  rootHeaderHeight(): number {
    return shellRootHeaderHeight(shellMetrics(), this.currentTab, this.libraryStickyExtra());
  }

  private consumeSharedLink(): void {
    if (!this.pageVisible) { return; }
    const problem: string = ShareInbox.takeError();
    if (problem.length > 0) { this.say(problem); }
    const link: string = ShareInbox.take();
    if (link.length === 0 || link === this.discover.pageUrl) { return; }
    this.selectTab(TAB_DISCOVER);
    this.discover.address = link;
    this.discover.visit();
  }

  private consumeWidgetLaunch(): void {
    if (!this.pageVisible || !WidgetLaunch.takeTasks()) { return; }
    this.showBrowser();
    this.selectTab(TAB_TASKS);
    const id: string = WidgetLaunch.takeTargetId();
    const kind: string = WidgetLaunch.takeTargetKind();
    if (id.length > 0 && (kind === 'task' || kind === 'batch')) {
      this.tasks.focusFromWidget(id, kind);
    }
  }

  private hostContext(): common.UIAbilityContext {
    const ui: UIContext | undefined = this.ui;
    if (ui === undefined) { throw new Error('ShellViewModel 尚未绑定 UIContext'); }
    return ui.getHostContext() as common.UIAbilityContext;
  }

  private clearFocus(): void {
    const ui: UIContext | undefined = this.ui;
    if (ui !== undefined) { ui.getFocusController().clearFocus(); }
  }

  private buildPort(): UiPort {
    const port: UiPort = new UiPort();
    port.say = (text: string): void => { this.say(text); };
    port.context = (): common.UIAbilityContext => this.hostContext();
    port.switchTab = (index: number): void => { this.selectTab(index); };
    port.showBrowser = (): void => { this.showBrowser(); };
    port.showResults = (): void => { this.showResults(); };
    port.focusLibrary = (name: string): void => {
      this.library.focus(name);
      this.selectTab(TAB_LIBRARY);
      this.library.refreshCatalog().catch((): void => this.say('图库整理信息读取失败，请重试'));
    };
    port.openSourcePage = (url: string): void => {
      if (!url.startsWith('http')) { return; }
      this.showBrowser();
      this.discover.address = url;
      this.selectTab(TAB_DISCOVER);
      this.discover.visit();
    };
    port.openViewer = (item: DownloadItem, rename: boolean, siblings: string[], posterUri: string): void => {
      this.openViewer(item, rename, siblings, posterUri);
    };
    port.openImageEditor = (id: string): void => { this.openImageEditor(id); };
    port.confirm = (title: string, message: string, confirmText: string, onConfirm: () => void,
      destructive: boolean = false): void => {
      const ui: UIContext | undefined = this.ui;
      if (ui === undefined) { return; }
      ui.showAlertDialog(SheetStyle.confirmation({
        title: title,
        message: message,
        backgroundColor: SheetStyle.background(),
        systemMaterial: SheetStyle.dialogMaterial(),
        primaryButton: {
          value: '取消', action: (): void => {
          }
        },
        secondaryButton: {
          value: confirmText, fontColor: destructive ? Palette.warning : undefined, action: onConfirm
        }
      }));
    };
    return port;
  }
}
