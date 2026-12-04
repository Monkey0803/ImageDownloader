import { PreviewOverlayState } from '../model/PreviewOverlayState';
import { PREVIEW_LIFECYCLE } from '../model/PreviewLifecycle';
import { common } from '@kit.AbilityKit';
import { LengthMetrics } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { HdsNavigation, HdsNavigationTitleMode, HdsNavDestinationTitleMode, HdsNavigationTitleBarOptions,
  HdsNavDestination, HdsNavigationTitleBarStyle, HdsTabs,
  HdsTabsController, HdsTabsFloatingStyle,
  HdsTitleBarContentStyle, SystemMaterialParams,
  TitleBarStyleOptions, TextStyleMode, ScrollEffectType, BlurStrategy, BottomBuilderShowType, hdsMaterial } from '@kit.UIDesignKit';
import { DownloadItem, PictureItem } from '../model/Models';
import { TAB_DISCOVER, TAB_LIBRARY, TAB_TASKS, TAB_SETTINGS, ROUTE_RESULTS,
  ROUTE_DISCOVER_PREVIEW, ROUTE_VIEWER, ROUTE_EDITOR, ROUTE_BATCH_PREVIEW,
  settingsRouteTitle } from '../model/Navigation';
import { DownloadStore, StoreNotice } from '../service/DownloadStore';
import { LIBRARY_CATALOG } from '../service/LibraryCatalog';
import { UiPort } from '../service/UiPort';
import { ShareInbox } from '../service/ShareInbox';
import { WidgetLaunch } from '../service/WidgetLaunch';
import { DiscoverViewModel } from '../viewmodel/DiscoverViewModel';
import { DeviceViewModel } from '../viewmodel/DeviceViewModel';
import { LibraryViewModel } from '../viewmodel/LibraryViewModel';
import { SettingsViewModel } from '../viewmodel/SettingsViewModel';
import { TasksViewModel } from '../viewmodel/TasksViewModel';
import { Control, Font, Layout, Palette, Radius, Space } from '../theme/Tokens';
import { ScreenMetrics } from '../theme/Metrics';
import { SheetStyle } from '../theme/SheetStyle';
import { AppSheet } from '../view/AppSheet';
import { AppSearch } from '../view/AppSearch';
import { BATCH_PAGE_NAME, BatchPagePanel, BatchPreview } from '../view/BatchPagePanel';
import { DownloadReview } from '../view/shell/DownloadReview';
import { DiscoverTitleBar } from '../view/DiscoverTitleBar';
import { LibraryTitleBar } from '../view/LibraryTitleBar';
import { TasksTitleBar, TasksSourceFilter } from '../view/TasksTitleBar';
import { ToastLatch } from '../util/Toast';
import { NoticeDialogLatch } from '../util/NoticeDialog';
import { DiscoverScreen } from '../view/screens/DiscoverScreen';
import { BrowserLibrarySheet } from '../view/BrowserLibrarySheet';
import { DiscoverPreview } from '../view/DiscoverPreview';
import { Viewer } from './Viewer';
import { ImageEditor } from './ImageEditor';
import { ViewerRequest } from '../viewmodel/ViewerViewModel';
import { LibraryScreen } from '../view/screens/LibraryScreen';
import { SettingsScreen } from '../view/screens/SettingsScreen';
import { TasksScreen } from '../view/screens/TasksScreen';
import { GripChip, PrivacyVeil, SelectionDock, ToTopButton } from '../view/shell/Chrome';
import { Glyph } from '../view/Icons';
import { IconButton, PersistentNotice, PillButton, RenameDialog, TABS, TabItem } from '../view/Widgets';
import { SCREEN_INSETS } from '../theme/Metrics';
import { MaterialController } from '../service/MaterialController';
import { ThumbnailImages } from '../service/ThumbnailImages';
import { appLock, AppLockService } from '../service/AppLockService';
import { AppLockVeil } from '../view/AppLockVeil';
import { HdsShellPlan, hdsShellPlan } from '../util/HdsShellPolicy';

/**
 * 应用外壳（Index）。
 *
 * 这里**只做四件事**，页面内容全部交给四个 Screen 组件：
 *
 * 1. **壳层状态**：当前页签、页面是否在前台，以及页面提示的生命周期；
 * 2. **装配 ViewModel**：五个 ViewModel 在这里各建一次，并共用一个 `UiPort`
 *    （提示、Context、推预览页、切页签、确认框的唯一出口，见 service/UiPort.ets）；
 * 3. **数据同步**：订阅 `DownloadStore` 的变更，把 ViewModel 拉回一致；
 * 4. **浮层与页签栏**：返回顶部按钮、选择条、握姿胶囊、防窥遮罩、改名弹窗 ——
 *    这些定位在滚动内容之外，只能由壳来画。
 *
 * 拆分前这个文件有 2393 行，四个页面加全部业务逻辑都长在同一个 `struct` 里；
 * 现在它只负责「谁在什么时候显示」。
 */
@Entry
@ComponentV2
struct Index {
  private stack: NavPathStack = new NavPathStack();
  private tabs: HdsTabsController = new HdsTabsController();
  private tabsReady: boolean = false;
  private settingsScroller: Scroller = new Scroller();
  private settingsDetailScroller: Scroller = new Scroller();
  @Local private settingsRevision: number = 0;
  /** 页面是否在前台：图库预览页盖在上面时不要把这边的提示取走。 */
  @Local private pageVisible: boolean = true;
  /**
   * 失败与降级结果：系统 CustomDialog 承载，常驻到用户明确关闭。
   * 文案与动作可观察，任务页内嵌提示和系统弹窗共享同一份状态。
   */
  @Local private notice: NoticeDialogLatch = new NoticeDialogLatch();
  /** 页面销毁后不再弹提示，见 util/Toast.ets。 */
  private toast: ToastLatch = new ToastLatch();
  /**
   * 五个 ArkUI V2 ViewModel 由壳层持有，并通过 @Param 传给子页面。
   * @ObservedV2 / @Trace 负责把业务状态变化同步到这些页面。
   */
  @Local private discover: DiscoverViewModel = new DiscoverViewModel();
  @Local private tasks: TasksViewModel = new TasksViewModel();
  @Local private library: LibraryViewModel = new LibraryViewModel();
  @Local private settings: SettingsViewModel = new SettingsViewModel();
  @Local private device: DeviceViewModel = new DeviceViewModel();

  /**
   * 应用锁单例的引用。
   *
   * `@Monitor` 只能监听组件自己的状态变量路径，所以借一个 `@Local` 挂靠（与 `device.peeking`
   * 同一套路）：应用锁遮罩盖不住系统弹窗，锁定 / 未就绪时必须把提示收起来。
   */
  @Local private lockState: AppLockService = appLock;
  @Local private currentTab: number = TAB_DISCOVER;
  /** 浏览扫描是发现页首页；图片结果从“查看图片”进入。 */
  @Local private browserOpen: boolean = true;
  @Local private resultsFiltersOpen: boolean = false;

  @Monitor('browserOpen')
  private browserModeChanged(monitor: IMonitor): void {
    this.syncNoticeDialog();
  }
  @Local private previewIds: string[] = [];
  @Local private previewStartId: string = '';
  @Local private previewPanels: PreviewOverlayState = new PreviewOverlayState();
  @Local private previewOpen: boolean = false;
  @Local private currentDestination: string = '';
  @Local private viewerRequest: ViewerRequest = {};
  @Local private editorId: string = '';
  @Local private batchPreviewPicture: PictureItem | undefined = undefined;
  @Local private batchPreviewReferer: string = '';
  private viewerBack: () => boolean = (): boolean => false;
  private editorBack: () => boolean = (): boolean => true;

  private topRoute(): string {
    const paths: string[] = this.stack.getAllPathName();
    return paths.length > 0 ? paths[paths.length - 1] : '';
  }

  private hasRoute(name: string): boolean { return this.stack.getAllPathName().indexOf(name) >= 0; }

  private pushRoute(name: string): void {
    if (name !== ROUTE_RESULTS) { this.resultsFiltersOpen = false; }
    if (this.topRoute() !== name) { this.stack.pushPath({ name: name }); }
    this.currentDestination = name;
    this.pageVisible = name !== ROUTE_VIEWER && name !== ROUTE_EDITOR;
  }

  private popRoute(): void {
    const leaving: string = this.topRoute();
    if (leaving === ROUTE_RESULTS) { this.resultsFiltersOpen = false; }
    if (this.stack.size() > 0) { this.stack.pop(); }
    if (settingsRouteTitle(leaving).length > 0) { this.settingsRevision++; }
    if (leaving === ROUTE_BATCH_PREVIEW) { this.batchPreviewPicture = undefined; }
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

  private showResults(): void {
    // 从地址栏进入结果页时先结束输入，避免新标题栏搜索继承焦点并自动弹键盘。
    this.getUIContext().getFocusController().clearFocus();
    this.discover.browserPanel = '';
    if (this.topRoute() === BATCH_PAGE_NAME) { this.popRoute(); }
    while (this.hasRoute(ROUTE_RESULTS) && this.topRoute() !== ROUTE_RESULTS) { this.popRoute(); }
    while (this.stack.size() > 0 && !this.hasRoute(ROUTE_RESULTS)) { this.popRoute(); }
    if (!this.hasRoute(ROUTE_RESULTS)) { this.pushRoute(ROUTE_RESULTS); }
    this.browserOpen = false;
  }

  private showBrowser(): void {
    this.resultsFiltersOpen = false;
    this.discover.closeReview();
    while (this.stack.size() > 0) { this.popRoute(); }
    this.browserOpen = true;
  }

  @Monitor('discover.batchOpen')
  private batchRouteChanged(monitor: IMonitor): void {
    if (this.discover.batchOpen && !this.hasRoute(BATCH_PAGE_NAME)) {
      this.pushRoute(BATCH_PAGE_NAME);
    } else if (!this.discover.batchOpen && this.hasRoute(BATCH_PAGE_NAME)) {
      while (this.topRoute() !== BATCH_PAGE_NAME && this.stack.size() > 0) { this.popRoute(); }
      if (this.topRoute() === BATCH_PAGE_NAME) { this.popRoute(); }
    }
  }

  @Monitor('device.peeking')
  private peekingChanged(monitor: IMonitor): void {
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
  private lockChanged(monitor: IMonitor): void {
    if (this.lockState.locked) {
      this.resultsFiltersOpen = false;
      this.discover.closeReview();
    }
    this.syncNoticeDialog();
  }

  /**
   * 商店的刷新回调。
   *
   * 必须是**具名字段**而不是 `initialize(context, () => ...)` 里的内联箭头函数：
   * `DownloadStore.initialize` 会把它存进 `listeners`，而注销要求传同一个引用。
   * 内联写法根本拿不到那个引用，页面销毁后回调仍会被调用（往已销毁的组件上写 @State）。
   */
  private listener: (change?: string) => void = (change: string = 'content'): void => {
    this.storeChanged(change);
  };
  private catalogListener: () => void = (): void => { this.library.catalogChanged(); };
  private foregroundListener: (visible: boolean) => void = (visible: boolean): void => {
    if (!visible) { this.library.cancelAnalysis(); this.library.cancelSimilar(); }
  };
  private sharedLinkListener: () => void = (): void => { this.consumeSharedLink(); };
  private widgetLaunchListener: () => void = (): void => { this.consumeWidgetLaunch(); };

  aboutToAppear(): void {
    const context: common.UIAbilityContext = this.hostContext();
    appLock.attach(context);
    this.toast.bind(this.getUIContext(), (): number => {
      if (this.currentTab === TAB_DISCOVER && !this.browserOpen) {
        return SCREEN_INSETS.safeBottom + (this.discover.selectedTotal > 0 ? 96 : 0);
      }
      return ScreenMetrics.tabBarSpace(SCREEN_INSETS.safeBottom)
        + (this.currentTab === TAB_LIBRARY && this.library.selecting ? 76 : 0);
    });
    this.notice.bind(this.getUIContext(), (): void => { this.noticeCard() },
      (): number => this.noticeTopInset(), (text: string): void => { this.say(text); });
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

  /**
   * 图库预览页推上来时 Index 会 onPageHide：这一页要停掉「取走商店提示」这件事。
   * 两个页面都挂了商店的刷新回调，谁先跑谁把 pendingNotice 拿走 —— 后取的那个
   * 才有机会说出口，被盖住的 Index 先抢走就等于这条提示没人看见。
   */
  onPageShow(): void {
    this.pageVisible = this.currentDestination !== ROUTE_VIEWER && this.currentDestination !== ROUTE_EDITOR;
    if (this.currentTab === TAB_LIBRARY) {
      this.library.refreshCatalog().catch((): void => this.say('图库整理信息读取失败，请重试'));
    }
    this.syncNoticeDialog();
    this.flushNotice();
    this.consumeSharedLink();
    this.consumeWidgetLaunch();
  }

  onPageHide(): void {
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

  onBackPress(): boolean {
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
    if (this.topRoute() === BATCH_PAGE_NAME) {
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

  /**
   * 页面销毁时把挂出去的东西都摘掉：商店回调、传感器回调、排队中的重扫和提示。
   *
   * 重扫最多 8×500ms，页面没了还继续注入脚本是白跑；
   * 商店回调不摘的话，之后每次数据变化都会打到已经销毁的组件上。
   */
  aboutToDisappear(): void {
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
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  // ------------------------------------------------------------------ 装配

  /**
   * 把 ViewModel 需要的界面能力收成一个端口交给它们。
   *
   * 用 `UiPort` 而不是五个 ViewModel 各持一堆回调，是为了让「谁能碰界面」只有一个答案；
   * 默认实现是空操作，这里逐项换成真实现。
   */
  private buildPort(): UiPort {
    const port: UiPort = new UiPort();
    port.say = (text: string): void => {
      this.say(text);
    };
    port.context = (): common.UIAbilityContext => this.hostContext();
    port.switchTab = (index: number): void => {
      this.selectTab(index);
    };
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
      this.getUIContext().showAlertDialog(SheetStyle.confirmation({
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

  /** 商店里的数据变了：把 ViewModel 拉回一致，再取一次攒下的提示。 */
  private storeChanged(change: string = 'content'): void {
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
   * 预览组件自己负责取记录、改名与文件操作，
   * 这里只把「看哪一条」「给不给改名」和**可以左右滑的那一批**传过去。
   */
  private openViewer(item: DownloadItem, rename: boolean, siblings: string[], posterUri: string): void {
    // 发现页预览（浮层）不应该盖在图库/任务预览下面：先收掉，避免返回时两套预览叠在一起。
    if (this.previewOpen) { this.closeDiscoverPreview(); }
    // 先把自己标成「不在前台」再推页：转场中不能抢先取走商店提示。
    // 这期间若有个投递失败触发了 notify，本页会先把商店里的提示取走、弹在一个马上被盖住的
    // Toast 上，预览页再取就是空串 —— 提示等于被吞了。回来时 onPageShow 会重新置 true。
    this.pageVisible = false;
    this.syncNoticeDialog();
    // 用 UIContext 上的 Router，不用全局 router 模块：后者在 API 18 起已废弃。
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

  private openImageEditor(id: string): void {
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

  private openDiscoverPreview(uid: string): void {
    const ids: string[] = this.discover.visiblePictures.map((item): string => item.uid);
    if (ids.indexOf(uid) < 0) { return; }
    this.previewPanels.reset();
    this.previewIds = ids;
    this.previewStartId = uid;
    this.previewOpen = true;
    this.pushRoute(ROUTE_DISCOVER_PREVIEW);
  }

  private openQuickDiscoverPreview(uid: string): void {
    if (!this.discover.pictures.some((item): boolean => item.uid === uid)) { return; }
    this.previewPanels.reset();
    this.previewIds = [uid];
    this.previewStartId = uid;
    this.previewOpen = true;
    this.pushRoute(ROUTE_DISCOVER_PREVIEW);
  }

  private closeDiscoverPreview(): void {
    if (!this.previewOpen) { return; }
    this.discover.closeReview();
    this.previewPanels.reset();
    this.previewOpen = false;
    this.discover.closeInspection();
    this.previewIds = [];
    this.previewStartId = '';
    if (this.topRoute() === ROUTE_DISCOVER_PREVIEW) { this.popRoute(); }
  }

  // ------------------------------------------------------------------ 提示

  /** 商店里攒下的提示（投递失败之类）由当前可见的那一页负责弹一次。 */
  private flushNotice(): void {
    if (!this.pageVisible) {
      return;
    }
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
  private say(text: string): void {
    if (!this.device.peeking) { this.toast.show(text); }
  }

  /** 「查看」= 收起提示并切到图库；其它提示没有后续动作。 */
  private takeNoticeAction(): void {
    const action: string = this.notice.action;
    this.notice.dismiss();
    if (action === 'library') { this.selectTab(TAB_LIBRARY); }
  }

  /**
   * 常驻提示此刻该不该显示。
   *
   * 系统弹窗层比页面内的防窥遮罩 / 应用锁遮罩更高，所以这些状态只能靠自己收起。
   */
  private noticeHidden(): boolean {
    return !this.pageVisible || this.device.peeking || !appLock.ready || appLock.locked;
  }

  /** 所有会影响可见性的入口都只调这一个方法，避免漏掉某条收起的路径。 */
  private inlineNotice(): boolean {
    return (this.currentTab === TAB_TASKS || (this.currentTab === TAB_DISCOVER && !this.browserOpen))
      && this.notice.action === 'library' && this.notice.text.length > 0;
  }

  private syncNoticeDialog(): void {
    if (this.noticeHidden() || this.inlineNotice()) {
      this.notice.suspend();
    } else {
      this.notice.resume();
    }
  }

  /** 弹窗内容；表面（底色 / 圆角 / 阴影 / 沉浸光感材质）由弹窗容器渲染。 */
  @Builder
  private noticeCard() {
    PersistentNotice({ text: this.notice.text, actionLabel: this.notice.label(),
      cardWidth: this.notice.cardWidth,
      onAction: (): void => { this.takeNoticeAction(); },
      onDismiss: (): void => { this.notice.dismiss(); } })
  }

  /** 弹窗离屏幕顶部的距离：挂在标题栏下方，随当前页签的表头高度变。 */
  private noticeTopInset(): number {
    return this.currentTab === TAB_LIBRARY
      ? ScreenMetrics.topInsetWithHeader(SCREEN_INSETS.safeTop, ScreenMetrics.libraryHeaderHeight())
        + this.libraryStickyExtra() + Space.s8
      : (this.currentTab === TAB_DISCOVER ? ScreenMetrics.topInsetForDiscover(SCREEN_INSETS.safeTop)
        : this.currentTab === TAB_SETTINGS ? ScreenMetrics.topInsetForSettings(SCREEN_INSETS.safeTop)
          : ScreenMetrics.topInsetForTasks(SCREEN_INSETS.safeTop, this.tasks.showCollections())) + Space.s8;
  }

  // ------------------------------------------------------------------ 返回顶部

  /**
   * 当前页签自己的「滚远了没有」。
   *
   * 只有任务 / 图库挂这颗按钮：发现页的浏览结果没有浮动页签栏可依附，
   * 滚动状态仍由 DiscoverViewModel 维护（扫图、结果切换要用），只是不再驱动按钮。
   */
  private topVisible(): boolean {
    if (this.currentTab === TAB_TASKS) {
      return this.tasks.scrolled;
    }
    if (this.currentTab === TAB_LIBRARY) {
      return this.library.scrolled;
    }
    // 结果页的头部会随网格滚走，这里用悬浮按钮补一个一键回顶。
    return this.currentTab === TAB_DISCOVER && !this.browserOpen && this.discover.scrolled;
  }

  private scrollToTop(): void {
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

  /**
   * 返回顶部按钮离底边的距离：紧贴浮动页签栏上沿再往上 8vp。
   *
   * 不能按 `tabBarSpace()` 算 —— 那是「滚动内容要为页签栏让出的高度」
   * （页签 56 + 16 间距 + 安全区），和浮动页签栏的实际上边差一个 16，
   * 按钮会飘在半空，且带不带手势条的设备上间距还不一样。这里直接读页签栏自己的几何。
   */
  private toTopBottomInset(): number {
    const plan: HdsShellPlan = this.shellPlan();
    return plan.bottomMargin + ScreenMetrics.navHeight() + Space.s8;
  }

  /**
   * 按钮的左右页边距：与标题栏 / 页签栏共用同一套口径，顺带让开挖孔与侧边安全区。
   *
   * 注意 HDS 浮动页签栏的宽度由它自己按屏宽和页签数决定（默认比「满宽减页边距」窄），
   * 所以这里对齐的是**页面内容边距**，不是页签胶囊的左右边缘。
   */
  private toTopSideInset(): number {
    return Math.max(Layout.pagePad, SCREEN_INSETS.safeLeft, SCREEN_INSETS.safeRight);
  }

  private browserSheetHeight(): number {
    const count: number = this.discover.browserPanel === 'bookmarks'
      ? this.discover.bookmarks.length : this.discover.history.length;
    return Math.min(ScreenMetrics.height() * 0.6,
      Math.max(200, 150 + count * 64 + SCREEN_INSETS.safeBottom));
  }

  private selectTab(index: number, fromTabs: boolean = false): void {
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
    }
    if (!fromTabs && this.tabsReady) { this.tabs.changeIndex(index); }
  }

  private shellPlan(): HdsShellPlan {
    const supported: boolean = MaterialController.hdsParams(this.settings.materialType, this.settings.materialLevel,
      this.settings.lightEffect).materialType !== hdsMaterial.MaterialType.NONE;
    return hdsShellPlan(this.currentTab, this.browserOpen, this.settings.lightEffect,
      this.settings.materialType, supported, SCREEN_INSETS.safeBottom);
  }

  private tabsStyle(): HdsTabsFloatingStyle {
    const plan: HdsShellPlan = this.shellPlan();
    const barWidth: number = ScreenMetrics.tabBarWidth();
    const style: HdsTabsFloatingStyle = {
      barWidth: { smallWidth: barWidth, mediumWidth: barWidth, largeWidth: barWidth },
      barBottomMargin: plan.bottomMargin, thermoCtrl: plan.tabMaterial,
      barSideMargin: ScreenMetrics.tabSideMargin(),
      adaptToHandedness: DownloadStore.gripEnabled
    };
    style.systemMaterialEffect = MaterialController.hdsParams(this.settings.materialType, this.settings.materialLevel,
      plan.tabMaterial);
    style.gradientMask = { maskColor: Color.Transparent };
    return style;
  }

  /** 根页与子页面共用 HDS 标题材质；静止透明，滚动后才出现玻璃背板。 */
  private titleStyle(scrollEffect: boolean = true, scrollStart: number = 0): TitleBarStyleOptions {
    const content: HdsTitleBarContentStyle = {
      titleStyle: { mainTitleColor: Palette.fontPrimary, subTitleColor: Palette.fontSecondary },
      menuStyle: { textColor: Palette.fontPrimary, iconColor: Palette.fontPrimary },
      backIconStyle: { iconColor: Palette.fontPrimary, backgroundColor: Palette.card },
      dividerStyle: { dividerColor: Palette.divider }
    };
    const plan: HdsShellPlan = this.shellPlan();
    const wantsGlass: boolean = plan.wantsTitleGlass && !this.device.peeking;
    // 系统材质受设备能力限制；模拟器上通常为 NONE，此时靠原生模糊补滚动玻璃观感。
    const material: SystemMaterialParams = MaterialController.hdsParams(this.settings.materialType,
      this.settings.materialLevel, wantsGlass);
    const materialActive: boolean = wantsGlass && material.materialType !== hdsMaterial.MaterialType.NONE;
    // 静止态保持透明；滚动后材质开启时用半透明玻璃，关闭 / 无材质 / 防窥回退语义实色。
    const scrolledSurface: ResourceColor = wantsGlass ? Palette.titleGlass : Palette.bg;
    const original: HdsNavigationTitleBarStyle = {
      contentStyle: content, backgroundStyle: { backgroundColor: Color.Transparent, maskExtraHeight: 0 }
    };
    const scrolled: HdsNavigationTitleBarStyle = {
      contentStyle: content, backgroundStyle: { backgroundColor: scrolledSurface, maskExtraHeight: 0 }
    };
    const style: TitleBarStyleOptions = scrollEffect
      ? {
        originalStyle: original, scrollEffectStyle: scrolled, thermoCtrl: materialActive,
        blurStrategy: wantsGlass ? BlurStrategy.ADAPTIVE : BlurStrategy.DISABLE,
        systemMaterialEffect: material,
        scrollEffectOpts: {
          enableScrollEffect: true,
          scrollEffectType: materialActive ? ScrollEffectType.IMMERSIVE_GRADIENT_BLUR
            : ScrollEffectType.COMMON_BLUR,
          blurEffectiveStartOffset: LengthMetrics.vp(scrollStart),
          blurEffectiveEndOffset: LengthMetrics.vp(scrollStart + 20)
        }
      }
      : {
        // 没有绑定滚动容器时不要开热控与渐变模糊遮罩：MaskBlur 会越过标题栏下边界
        // 往内容区多铺一段（实测约 32vp），压在地址栏下方第一个内容上。
        originalStyle: scrolled, scrollEffectStyle: scrolled, thermoCtrl: false,
        blurStrategy: wantsGlass ? BlurStrategy.ADAPTIVE : BlurStrategy.DISABLE,
        systemMaterialEffect: material
      };
    return style;
  }

  /** 任务控件浮在 HDS 标题之上；只有设备不支持系统材质时用原生模糊补滚动玻璃观感。 */
  private titleFallbackBlur(): BlurStyle {
    const plan: HdsShellPlan = this.shellPlan();
    if (this.device.peeking || !plan.wantsTitleGlass || plan.titleMaterial) {
      return BlurStyle.NONE;
    }
    return BlurStyle.COMPONENT_THIN;
  }

  @Builder
  private discoverTitleContent() {
    DiscoverTitleBar({ discover: this.discover, browserOpen: this.browserOpen,
      onOpenBrowser: (): void => { this.showBrowser(); this.discover.resumeBrowser(); } })
  }

  @Builder
  private resultsTitleContent() {
    Row() {
      if (this.device.peeking) {
        Text($r('app.string.privacy_title_hidden'))
          .fontSize(Font.title).lineHeight(Font.titleLine).fontWeight(FontWeight.Medium)
          .fontColor(Palette.fontPrimary).maxLines(1)
      } else {
        Row({ space: Space.s8 }) {
          Column() {
            AppSearch({ text: this.discover.filterText, placeholder: '搜索图片',
              inputId: 'discover-results-search',
              useImmersiveMaterial: this.settings.lightEffect && this.settings.materialType !== 'none',
              onChange: (value: string): void => { this.discover.filterText = value; } })
          }.layoutWeight(1)
          IconButton({ glyph: this.discover.allVisibleSelected ? 'checkCircle' : 'circle',
            glyphSize: 20, diameter: 40, plain: true,
            active: this.discover.visiblePictures.length > 0,
            tone: this.discover.visiblePictures.length === 0 ? Palette.fontTertiary
              : this.discover.allVisibleSelected ? Palette.brand : Palette.fontPrimary,
            accessibilityLabel: this.discover.allVisibleSelected ? '反选' : '全选',
            onAction: (): void => {
              this.getUIContext().getFocusController().clearFocus();
              this.discover.toggleVisibleSelection();
            } })
          IconButton({ glyph: 'sliders', diameter: 40, plain: true,
            tone: this.resultsFiltersOpen || this.discover.hasFilters() ? Palette.brand : Palette.fontPrimary,
            accessibilityLabel: '更多筛选',
            onAction: (): void => {
              this.getUIContext().getFocusController().clearFocus();
              this.resultsFiltersOpen = true;
            } })
        }.width('100%').alignItems(VerticalAlign.Center)
      }
    }
    .width('100%').height(ScreenMetrics.hdsMainTitleHeight())
    .alignItems(VerticalAlign.Center)
    .padding({ left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft) + Control.iconButton + Space.s12,
      right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight) })
  }

  /** 图库附加控件放在 HDS bottomBuilder，与主标题共享系统材质区域。 */
  @Builder
  private libraryTitleContent() {
    LibraryTitleBar({ library: this.library, settings: this.settings })
  }

  /** 网格/导入：图片段切网格形态，压缩包段换成导入。 */
  @Builder
  private libraryLeadingAction() {
    if (this.library.isZips()) {
      IconButton({ glyph: 'plus', diameter: 40, plain: true, accessibilityLabel: '导入压缩包',
        onAction: (): void => { this.library.importZip(); } })
    } else {
      IconButton({ glyph: this.library.squareTiles() ? 'grid' : 'image', diameter: 40, plain: true,
        accessibilityLabel: this.library.squareTiles() ? '切换为瀑布流' : '切换为三列方形',
        onAction: (): void => { this.library.toggleGridStyle(); } })
    }
  }

  @Builder
  private libraryFilterAction() {
    Stack({ alignContent: Alignment.TopEnd }) {
      IconButton({ glyph: 'sliders', diameter: 40, plain: true,
        tone: this.library.filterCount() > 0 ? Palette.brand : Palette.fontPrimary,
        accessibilityLabel: this.library.filterCount() > 0
          ? '筛选，已启用 ' + this.library.filterCount().toString() + ' 项' : '筛选',
        onAction: (): void => { this.library.sheet = 'filter'; } })
      if (this.library.filterCount() > 0) {
        Text(this.library.filterCount() > 9 ? '9+' : this.library.filterCount().toString())
          .fontSize(Font.caption).fontColor(Palette.fontOnPrimary).textAlign(TextAlign.Center)
          .width(Control.chip).height(Control.chip).borderRadius(Radius.full).backgroundColor(Palette.primaryButton)
          .hitTestBehavior(HitTestMode.None)
      }
    }
  }

  @Builder
  private librarySelectAction() {
    PillButton({ label: this.library.selecting ? '完成' : '选择', small: true, variant: 'flat',
      onAction: (): void => {
        if (this.library.selecting) { this.library.endSelection(); }
        else { this.library.startSelection(); }
      } })
  }

  /** 网格/导入 + 筛选 + 选择共用一块沉浸玻璃胶囊，材质与搜索框同源。 */
  @Builder
  private libraryActionGroup() {
    Stack() {
      Row({ space: Space.s2 }) {
        this.libraryLeadingAction()
        this.libraryFilterAction()
        this.librarySelectAction()
      }.alignItems(VerticalAlign.Center)
    }
    .height(Control.iconButton)
    .padding({ left: Space.s4, right: Space.s4 })
    .borderRadius(Radius.full)
    .backgroundColor($r('app.color.hm_value_chip_background'))
    .systemMaterial(MaterialController.glassMaterial(
      this.settings.lightEffect && this.settings.materialType !== 'none'))
  }

  /** 图库主标题行：搜索 + 共用玻璃操作组（标题与副标题已移除）。 */
  @Builder
  private librarySearchRow() {
    Row({ space: Space.s8 }) {
      Column() {
        AppSearch({
          placeholder: this.library.isZips() ? '搜索压缩包' : '搜索图片',
          text: this.library.query,
          useImmersiveMaterial: this.settings.lightEffect && this.settings.materialType !== 'none',
          onChange: (value: string): void => { this.library.setQuery(value); }
        })
      }.layoutWeight(1)
      this.libraryActionGroup()
    }.width('100%').height(ScreenMetrics.hdsMainTitleHeight())
      .alignItems(VerticalAlign.Center)
      .padding({ left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
        right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight) })
  }

  @Builder
  private rootMainContent() {
    if (this.device.peeking) {
      Text($r('app.string.privacy_title_hidden')).fontSize(Font.title).lineHeight(Font.titleLine)
        .fontColor(Palette.fontPrimary).width('100%')
        .height(ScreenMetrics.hdsMainTitleHeight())
        .padding({ left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
          right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight) })
    } else if (this.currentTab === TAB_TASKS) {
      // HDS 标题构建槽在任务状态刷新后会丢失触摸命中，任务控件由上层浮层绘制。
      Blank().height(ScreenMetrics.hdsMainTitleHeight())
    } else if (this.currentTab === TAB_LIBRARY) {
      this.librarySearchRow()
    } else {
      Row() {
        Column({ space: Space.s2 }) {
          Text('设置')
            .fontSize(Font.title).lineHeight(Font.titleLine).fontWeight(FontWeight.Medium)
            .fontColor(Palette.fontPrimary).maxLines(1)
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%').height(ScreenMetrics.hdsMainTitleHeight())
        .padding({ left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
          right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight) })
    }
  }

  private rootScrollers(): Scroller[] {
    if (this.currentTab === TAB_TASKS) { return [this.tasks.scrollController()]; }
    if (this.currentTab === TAB_LIBRARY) { return [this.library.scrollController()]; }
    return this.currentTab === TAB_SETTINGS ? [this.settingsScroller] : [];
  }

  /** List/WaterFlow 的初始原点为负 contentStartOffset；Scroll 的原点是0。 */
  private rootScrollStart(): number {
    if (this.currentTab === TAB_TASKS) {
      return -ScreenMetrics.topInsetForTasks(SCREEN_INSETS.safeTop, this.tasks.showCollections());
    }
    if (this.currentTab === TAB_LIBRARY) {
      return -ScreenMetrics.topInsetWithHeader(SCREEN_INSETS.safeTop, ScreenMetrics.libraryHeaderHeight());
    }
    return 0;
  }

  private rootTitleOptions(): HdsNavigationTitleBarOptions {
    return {
      // 普通窗口已把 HDS 标题放在状态栏下；不再追加窗口全屏方案的 safeTop。
      avoidLayoutSafeArea: false, enableComponentSafeArea: false,
      padding: { start: LengthMetrics.vp(ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft)),
        end: LengthMetrics.vp(ScreenMetrics.sideInset(SCREEN_INSETS.safeRight)) },
      style: this.titleStyle(true, this.rootScrollStart()),
      content: {
        stackBuilder: (): void => { this.rootMainContent(); },
        bottomBuilder: { builder: (): void => { this.rootBottomContent(); },
          height: Math.max(0, this.rootHeaderHeight() - ScreenMetrics.hdsMainTitleHeight()),
          showType: BottomBuilderShowType.DIRECTLY_SHOW }
      }
    };
  }

  @Builder
  private rootBottomContent() {
    Column() {
      if (!this.device.peeking && this.currentTab === TAB_LIBRARY) { this.libraryTitleContent() }
    }.width('100%').height(Math.max(0, this.rootHeaderHeight() - ScreenMetrics.hdsMainTitleHeight()))
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Start)
      // HDS 背景负责滚动后的玻璃背板；静止时保持透明，让内容区没有玻璃。
      .backgroundColor(this.shellPlan().wantsTitleGlass && !this.device.peeking
        ? Color.Transparent : Palette.bg)
  }

  /** 图库滚动出分组时，标题栏 bottomBuilder 需要额外让出的高度。 */
  private libraryStickyExtra(): number {
    return this.library.stickyGroup.length > 0 && !this.library.selecting
      ? Space.s8 + ScreenMetrics.libraryStickyHeight() : 0;
  }

  private rootHeaderHeight(): number {
    if (this.currentTab === TAB_DISCOVER) {
      return ScreenMetrics.addressBarHeight() + Layout.tbTitlePad * 2;
    }
    if (this.currentTab === TAB_TASKS) {
      return ScreenMetrics.tasksHeaderHeight(this.tasks.showCollections());
    }
    if (this.currentTab === TAB_LIBRARY) {
      // 主标题槽（搜索） + 分段行 + 可选吸顶分组行及其间距。
      return ScreenMetrics.hdsMainTitleHeight() + ScreenMetrics.libraryHeaderHeight()
        + Space.s8 + this.libraryStickyExtra();
    }
    return ScreenMetrics.rootTitleHeight(false);
  }

  @Builder
  private tabLabel(item: TabItem, index: number) {
    Column({ space: Space.s2 }) {
      Stack({ alignContent: Alignment.Center }) {
        Glyph({ glyph: item.glyph, glyphSize: Control.icon, glyphWeight: this.currentTab === index ? 2 : 1.7,
          glyphTone: this.currentTab === index ? Palette.tabSelected : Palette.fontPrimary })
      }.width(26).height(26)
      Text(item.label).fontSize(Font.tab).lineHeight(Font.captionLine)
        .fontColor(this.currentTab === index ? Palette.tabSelected : Palette.fontPrimary)
    }
    .width('100%').height(ScreenMetrics.navHeight())
    // SDK 26.0.0 的 floating 背景不响应 barBackgroundColor；原标签填充拼成实色胶囊。
    .backgroundColor(this.shellPlan().tabMaterial ? Color.Transparent : Palette.card)
    .borderRadius({ topLeft: index === TAB_DISCOVER ? ScreenMetrics.navHeight() / 2 : 0,
      bottomLeft: index === TAB_DISCOVER ? ScreenMetrics.navHeight() / 2 : 0,
      topRight: index === TAB_SETTINGS ? ScreenMetrics.navHeight() / 2 : 0,
      bottomRight: index === TAB_SETTINGS ? ScreenMetrics.navHeight() / 2 : 0 })
    .clip(false)
    .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    .onClick((): void => { this.selectTab(index); })
    .accessibilityText(item.label).accessibilitySelected(this.currentTab === index)
  }

  @Builder
  private resultsToolbar() {
    Column() {
      SelectionDock({ discover: this.discover, device: this.device })
    }
    .width('100%')
    .padding({ left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
      right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight) })
  }

  @Builder
  private batchToolbar() {
    Row({ space: Space.s8 }) {
      if (this.discover.batchResolving) {
        PillButton({ label: '停止解析', variant: 'tonal', small: true,
          onAction: (): void => { this.discover.stopBatchPages(); } })
      }
      Blank()
      PillButton({ label: '加入任务 · ' + this.discover.batchEligibleCount.toString() + ' 张',
        variant: 'primary', small: true,
        active: this.discover.batchEligibleCount > 0 && !this.discover.batchResolving && !this.discover.batchHandling,
        onAction: (): void => { this.discover.openBatchReview(); } })
    }
    .width('100%')
    .padding({ left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
      right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight) })
  }

  @Builder
  private pageMap(name: string) {
    if (settingsRouteTitle(name).length > 0) {
      HdsNavDestination() {
        Stack() {
          SettingsScreen({ settings: this.settings, device: this.device, tasks: this.tasks,
            scroller: this.settingsDetailScroller, category: name })
          if (this.device.peeking) { PrivacyVeil({ device: this.device }) }
        }.width('100%').height('100%')
      }
      .titleBar({ avoidLayoutSafeArea: false, enableComponentSafeArea: false,
        style: this.titleStyle(true),
        content: { title: { mainTitle: this.device.peeking
          ? $r('app.string.privacy_title_hidden') : settingsRouteTitle(name) } } })
      // 与根页签保持一致：内容延伸到状态栏下，由页面自己用 safeTop + 标题槽占位。
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
      .bindToScrollable([this.settingsDetailScroller])
      .onBackPressed((): boolean => { this.popRoute(); return true; })
      .width('100%').height('100%').backgroundColor(Palette.bg)
    } else if (name === ROUTE_BATCH_PREVIEW) {
      HdsNavDestination() {
        if (this.batchPreviewPicture !== undefined) {
          BatchPreview({ picture: this.batchPreviewPicture, referer: this.batchPreviewReferer,
            onClose: (): void => { this.popRoute(); } })
        }
      }
      .hideTitleBar(true)
      .onBackPressed((): boolean => { this.popRoute(); return true; })
      .width('100%').height('100%').backgroundColor(Palette.bg)
    } else if (name === ROUTE_RESULTS) {
      HdsNavDestination() {
        Stack({ alignContent: Alignment.Bottom }) {
          DiscoverScreen({ discover: this.discover, settings: this.settings, device: this.device,
            page: 'results', browserOpen: false, filtersOpen: this.resultsFiltersOpen,
            onFiltersDismiss: (): void => { this.resultsFiltersOpen = false; },
            onOpenPreview: (uid: string): void => { this.openDiscoverPreview(uid); },
            onOpenQuickPreview: (uid: string): void => { this.openQuickDiscoverPreview(uid); } })
          if (!this.device.peeking && this.discover.scrolled) {
            ToTopButton({ mirror: this.device.gripLeft(), sideSpace: this.toTopSideInset(),
              bottomSpace: (this.discover.selectedTotal > 0 ? 0 : SCREEN_INSETS.safeBottom) + Space.s8,
              glass: this.shellPlan().titleMaterial,
              onTap: (): void => { this.discover.scrollToTop(); } })
          }
          if (!this.device.peeking && this.device.gripChipVisible()) {
            Column() { GripChip({ device: this.device }) }
              .width('100%').padding({ left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
                right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight),
                bottom: (this.discover.selectedTotal > 0 ? 0 : SCREEN_INSETS.safeBottom) + Space.s12 })
          }
          if (this.device.peeking) { PrivacyVeil({ device: this.device }) }
          if (!this.device.peeking) {
            DownloadReview({ discover: this.discover, active: this.currentDestination === ROUTE_RESULTS })
          }
        }.width('100%').height('100%')
      }
      .titleBar({ avoidLayoutSafeArea: false, enableComponentSafeArea: false,
        style: this.titleStyle(true, -ScreenMetrics.topInsetForDestination()),
        content: { stackBuilder: (): void => { this.resultsTitleContent(); } } })
      .titleMode(HdsNavDestinationTitleMode.MINI)
      // HDS 需要直接接收 @Builder 引用；包装成回调会在模拟器上渲染出空工具栏。
      .toolbarConfiguration(this.resultsToolbar)
      .hideToolBar(this.device.peeking || this.discover.selectedTotal === 0)
      .bindToScrollable([this.discover.scrollController()])
      .onBackPressed((): boolean => {
        if (this.discover.reviewKind.length > 0) { this.discover.closeReview(); return true; }
        if (this.resultsFiltersOpen) { this.resultsFiltersOpen = false; return true; }
        this.showBrowser(); return true;
      })
      .width('100%').height('100%').backgroundColor(Palette.bg)
    } else if (name === ROUTE_DISCOVER_PREVIEW) {
      HdsNavDestination() {
        Stack() {
          DiscoverPreview({ panels: this.previewPanels,
            foreground: PREVIEW_LIFECYCLE.foreground && this.currentDestination === ROUTE_DISCOVER_PREVIEW,
            discover: this.discover, ids: this.previewIds, startId: this.previewStartId,
            onClose: (): void => { this.closeDiscoverPreview(); },
            onEdit: (id: string): void => { this.openImageEditor(id); },
            onSourcePage: (): void => { this.showBrowser(); this.discover.resumeBrowser(); } })
          if (this.device.peeking) { PrivacyVeil({ device: this.device }) }
          if (!this.device.peeking) {
            DownloadReview({ discover: this.discover, active: this.currentDestination === ROUTE_DISCOVER_PREVIEW })
          }
        }.width('100%').height('100%')
      }
      .hideTitleBar(true)
      .onBackPressed((): boolean => {
        if (this.discover.reviewKind.length > 0) { this.discover.closeReview(); return true; }
        if (this.previewPanels.dismissTop()) { return true; }
        this.closeDiscoverPreview(); return true;
      })
      .width('100%').height('100%').backgroundColor(Color.Black)
    } else if (name === ROUTE_VIEWER) {
      HdsNavDestination() {
        Viewer({ request: this.viewerRequest,
          active: this.currentDestination === ROUTE_VIEWER && PREVIEW_LIFECYCLE.foreground,
          onBindBack: (handler: () => boolean): void => { this.viewerBack = handler; },
          onClose: (): void => { this.popRoute(); },
          onEdit: (id: string): void => { this.openImageEditor(id); } })
      }
      .hideTitleBar(true)
      .onBackPressed((): boolean => {
        if (!this.viewerBack()) { this.popRoute(); }
        return true;
      })
      .width('100%').height('100%').backgroundColor(Color.Black)
    } else if (name === ROUTE_EDITOR) {
      HdsNavDestination() {
        ImageEditor({ sourceId: this.editorId,
          onBindBack: (handler: () => boolean): void => { this.editorBack = handler; },
          onClose: (): void => { this.popRoute(); } })
      }
      .hideTitleBar(true)
      .onBackPressed((): boolean => { return this.editorBack(); })
      .width('100%').height('100%').backgroundColor(Palette.bg)
    } else if (name === BATCH_PAGE_NAME) {
      HdsNavDestination() {
        Stack() {
          BatchPagePanel({ discover: this.discover, active: this.currentDestination === BATCH_PAGE_NAME,
            onPreview: (picture: PictureItem, referer: string): void => {
              this.batchPreviewPicture = picture;
              this.batchPreviewReferer = referer;
              this.pushRoute(ROUTE_BATCH_PREVIEW);
            } })
          if (this.device.peeking) { PrivacyVeil({ device: this.device }) }
        }.width('100%').height('100%')
      }
      .titleBar({ avoidLayoutSafeArea: false, enableComponentSafeArea: true,
        style: this.titleStyle(),
        content: { title: {
          mainTitle: this.device.peeking ? $r('app.string.privacy_title_hidden')
            : this.discover.batchHandling ? '网页处理' : '批量链接',
          subTitle: this.device.peeking ? '' : this.discover.batchHandling ? '登录或验证后返回重试'
            : '每行一条链接，解析后选择要下载的图片'
        } } })
      .toolbarConfiguration(this.batchToolbar)
      .hideToolBar(this.device.peeking || this.discover.batchStage !== 'review' || this.discover.batchHandling)
      .onBackPressed((): boolean => {
        if (this.discover.reviewKind.length > 0) { this.discover.closeReview(); return true; }
        if (this.discover.batchHandling) { this.discover.finishBatchHandling(); return true; }
        if (this.discover.batchStage === 'review') { this.discover.cancelBatchReview(); return true; }
        this.discover.setBatchPanel(false);
        return true;
      })
      .width('100%').height('100%').backgroundColor(Palette.bg)
    }
  }

  @Builder
  private activeSheetContent() {
    if (this.currentTab === TAB_LIBRARY && this.library.renameId.length > 0) {
      RenameDialog({ heading: '重命名压缩包', initial: this.library.renameName,
        onSave: (name: string): void => { this.library.applyZipRename(name); },
        onClose: (): void => { this.library.cancelRename(); } })
    } else {
      BrowserLibrarySheet({ discover: this.discover,
        onClose: (): void => { this.discover.browserPanel = ''; } })
    }
  }

  // ------------------------------------------------------------------ 视图

  build() {
    Stack() {
    HdsNavigation(this.stack) {
      Stack({ alignContent: Alignment.Bottom }) {
        HdsTabs({ controller: this.tabs }) {
          TabContent() {
            Stack() {
              DiscoverScreen({ discover: this.discover, settings: this.settings, device: this.device,
                page: 'browser', browserOpen: true,
                completionNotice: this.inlineNotice() && !this.noticeHidden() ? this.notice.text : '',
                onNoticeAction: (): void => { this.takeNoticeAction(); },
                onNoticeDismiss: (): void => { this.notice.dismiss(); },
                onShowResults: (): void => { this.showResults(); },
                onOpenPreview: (uid: string): void => { this.openDiscoverPreview(uid); },
                onOpenQuickPreview: (uid: string): void => { this.openQuickDiscoverPreview(uid); } })
              if (this.device.peeking) { PrivacyVeil({ device: this.device }) }
              if (!this.device.peeking) {
                DownloadReview({ discover: this.discover,
                  active: this.currentTab === TAB_DISCOVER && this.currentDestination.length === 0 })
              }
            }.width('100%').height('100%')
          }.tabBar(this.tabLabel(TABS[TAB_DISCOVER], TAB_DISCOVER))
          TabContent() {
            Stack() {
              TasksScreen({ tasks: this.tasks,
                completionNotice: this.inlineNotice() && !this.noticeHidden() ? this.notice.text : '',
                onNoticeAction: (): void => { this.takeNoticeAction(); },
                onNoticeDismiss: (): void => { this.notice.dismiss(); },
                autoplay: this.settings.galleryAutoplay,
                active: this.currentTab === TAB_TASKS,
                foreground: this.pageVisible && PREVIEW_LIFECYCLE.foreground })
              if (this.device.peeking) { PrivacyVeil({ device: this.device }) }
            }.width('100%').height('100%')
          }
            .tabBar(this.tabLabel(TABS[TAB_TASKS], TAB_TASKS))
          TabContent() {
            Stack() {
              LibraryScreen({ library: this.library, active: this.currentTab === TAB_LIBRARY,
                autoplay: this.settings.galleryAutoplay,
                foreground: this.pageVisible && PREVIEW_LIFECYCLE.foreground })
              if (this.device.peeking) { PrivacyVeil({ device: this.device }) }
            }.width('100%').height('100%')
          }.tabBar(this.tabLabel(TABS[TAB_LIBRARY], TAB_LIBRARY))
          TabContent() {
            Stack() {
              SettingsScreen({ settings: this.settings, device: this.device,
                tasks: this.tasks, scroller: this.settingsScroller, refreshRevision: this.settingsRevision,
                onOpen: (route: string): void => {
                  this.settingsDetailScroller = new Scroller();
                  this.pushRoute(route);
                } })
              if (this.device.peeking) { PrivacyVeil({ device: this.device }) }
            }.width('100%').height('100%')
          }
            .tabBar(this.tabLabel(TABS[TAB_SETTINGS], TAB_SETTINGS))
        }
        .barOverlap(true).vertical(false).barPosition(BarPosition.End)
        .scrollable(false).animationDuration(0)
        .barHeight(this.shellPlan().showTabs ? ScreenMetrics.navHeight() : 0)
        .barFloatingStyle(this.tabsStyle())
        .blurStrategy(this.shellPlan().tabMaterial ? BlurStrategy.ADAPTIVE : BlurStrategy.DISABLE)
        .barBackgroundColor(this.shellPlan().tabMaterial ? Color.Transparent : Palette.card)
        .onChange((index: number): void => { this.selectTab(index, true); })
        .onAppear((): void => { this.tabsReady = true; this.tabs.changeIndex(this.currentTab); })
        .width('100%').height('100%')

      if (!this.previewOpen && this.currentTab === TAB_DISCOVER) {
        // Discover retains its existing address-bar overlay; other tabs use the native title region.
        Column() {
          if (this.device.peeking) {
            Text($r('app.string.privacy_title_hidden')).fontSize(Font.title)
              .fontColor(Palette.fontPrimary).width('100%')
          } else { this.discoverTitleContent() }
        }
          .width('100%').height(this.rootHeaderHeight() + SCREEN_INSETS.safeTop)
          .padding({ top: SCREEN_INSETS.safeTop + Layout.tbTitlePad, bottom: Layout.tbTitlePad })
          .backgroundColor(Palette.bg).position({ x: 0, y: 0 })
      }

      // 图库预览使用独立页面；发现页预览留在 Index 中复用当前扫描状态，
      // onBackPress 会优先关闭它，避免系统返回直接退出应用。

      if (!this.device.peeking && this.topVisible()
        && !(this.currentTab === TAB_LIBRARY && this.library.selecting)) {
        ToTopButton({
          mirror: this.device.gripLeft(),
          sideSpace: this.toTopSideInset(),
          bottomSpace: this.toTopBottomInset(),
          glass: this.shellPlan().tabMaterial,
          onTap: (): void => {
            this.scrollToTop();
          }
        })
      }

      AppSheet({
        visible: !this.device.peeking && ((this.currentTab === TAB_DISCOVER && this.browserOpen
          && this.discover.browserPanel.length > 0)
          || (this.currentTab === TAB_LIBRARY && this.library.renameId.length > 0)),
        initialSize: this.library.renameId.length > 0 ? SheetSize.FIT_CONTENT : this.browserSheetHeight(),
        onDismiss: (): void => {
          this.discover.browserPanel = '';
          this.library.cancelRename();
        }
      }) {
        this.activeSheetContent()
      }
      }
      .width('100%').height('100%').backgroundColor(Palette.bg)
    }
    .navDestination(this.pageMap)
    .mode(NavigationMode.Stack)
    .titleMode(HdsNavigationTitleMode.MINI)
    .titleBar(this.rootTitleOptions())
    .bindToScrollable(this.rootScrollers())
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    .hideBackButton(true)
    .hideTitleBar(this.previewOpen || this.currentTab === TAB_DISCOVER)
    .width('100%').height('100%')
    // 与 HDS 标题同位，覆盖原生标题的触摸层；只在根任务页显示。
    if (this.currentTab === TAB_TASKS && this.currentDestination.length === 0 && !this.previewOpen
      && !this.device.peeking) {
      Column() {
        TasksTitleBar({ tasks: this.tasks, settings: this.settings })
        if (this.tasks.showCollections()) { TasksSourceFilter({ tasks: this.tasks }) }
      }
      .width('100%')
      .height(ScreenMetrics.tasksHeaderHeight(this.tasks.showCollections()))
      .alignItems(HorizontalAlign.Start)
      .position({ x: 0, y: 0 })
      .backgroundBlurStyle(this.titleFallbackBlur())
    }
    if (!appLock.ready || appLock.locked) { AppLockVeil() }
    }
    .width('100%').height('100%').backgroundColor(Palette.bg)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
