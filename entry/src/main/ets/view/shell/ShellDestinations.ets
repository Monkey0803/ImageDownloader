import { HdsNavDestination, HdsNavDestinationTitleMode } from '@kit.UIDesignKit';
import { PictureItem } from '../../model/Models';
import { PreviewOverlayState } from '../../model/PreviewOverlayState';
import { ROUTE_DISCOVER_PREVIEW, ROUTE_RESULTS, settingsRouteTitle } from '../../model/Navigation';
import { DiscoverViewModel } from '../../viewmodel/DiscoverViewModel';
import { DeviceViewModel } from '../../viewmodel/DeviceViewModel';
import { SettingsViewModel } from '../../viewmodel/SettingsViewModel';
import { TasksViewModel } from '../../viewmodel/TasksViewModel';
import { ViewerRequest } from '../../viewmodel/ViewerViewModel';
import { HdsShellPlan } from '../../util/HdsShellPolicy';
import { shellMetrics, shellToTopSideInset } from '../../util/ShellGeometry';
import { SCREEN_INSETS, ScreenMetrics } from '../../theme/Metrics';
import { Palette, Space } from '../../theme/Tokens';
import { BatchPagePanel, BatchPreview } from '../BatchPagePanel';
import { PillButton } from '../Widgets';
import { DiscoverPreview } from '../DiscoverPreview';
import { SettingsScreen } from '../screens/SettingsScreen';
import { DiscoverScreen } from '../screens/DiscoverScreen';
import { Viewer } from '../../pages/Viewer';
import { ImageEditor } from '../../pages/ImageEditor';
import { shellTitleStyle } from './ShellStyle';
import { ResultsTitleContent } from './RootTitles';
import { DownloadReview } from './DownloadReview';
import { GripChip, PrivacyVeil, SelectionDock, ToTopButton } from './Chrome';

/**
 * HDS 路由目的地：每个组件自己持有完整的 `HdsNavDestination` 与标题 / 工具栏配置。
 *
 * Index 只保留 `pageMap(name)` 的业务分支和参数转发；返回链、滚动绑定、
 * 安全区与材质样式都在这里和原 `pageMap` 逐项对应，避免导航配置继续堆在外壳里。
 * 目的地组件不持有路由栈，关闭动作统一通过 `@Event` 回到 Index 的 push/pop。
 */

@ComponentV2
export struct SettingsRouteDestination {
  @Require @Param settings: SettingsViewModel;
  @Require @Param device: DeviceViewModel;
  @Require @Param tasks: TasksViewModel;
  @Require @Param scroller: Scroller;
  @Param category: string = '';
  @Require @Param plan: HdsShellPlan;
  @Param peeking: boolean = false;
  @Event onClose: () => void = (): void => {};

  build() {
    HdsNavDestination() {
      Stack() {
        SettingsScreen({ settings: this.settings, device: this.device, tasks: this.tasks,
          scroller: this.scroller, category: this.category })
        if (this.peeking) { PrivacyVeil({ device: this.device }) }
      }.width('100%').height('100%')
    }
    .titleBar({ avoidLayoutSafeArea: false, enableComponentSafeArea: false,
      style: shellTitleStyle(this.plan, this.settings, this.peeking, true),
      content: { title: { mainTitle: this.peeking
        ? $r('app.string.privacy_title_hidden') : settingsRouteTitle(this.category) } } })
    // 与根页签保持一致：内容延伸到状态栏下，由页面自己用 safeTop + 标题槽占位。
    .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    .bindToScrollable([this.scroller])
    .onBackPressed((): boolean => { this.onClose(); return true; })
    .width('100%').height('100%').backgroundColor(Palette.bg)
  }
}

@ComponentV2
export struct BatchPreviewDestination {
  @Param picture: PictureItem | undefined = undefined;
  @Param referer: string = '';
  @Event onClose: () => void = (): void => {};

  build() {
    HdsNavDestination() {
      if (this.picture !== undefined) {
        BatchPreview({ picture: this.picture, referer: this.referer,
          onClose: (): void => { this.onClose(); } })
      }
    }
    .hideTitleBar(true)
    .onBackPressed((): boolean => { this.onClose(); return true; })
    .width('100%').height('100%').backgroundColor(Palette.bg)
  }
}

@ComponentV2
export struct ResultsDestination {
  @Require @Param discover: DiscoverViewModel;
  @Require @Param device: DeviceViewModel;
  @Require @Param settings: SettingsViewModel;
  @Require @Param plan: HdsShellPlan;
  @Param peeking: boolean = false;
  @Param filtersOpen: boolean = false;
  @Param currentDestination: string = '';
  @Event onFiltersDismiss: () => void = (): void => {};
  @Event onOpenFilters: () => void = (): void => {};
  @Event onOpenPreview: (uid: string) => void = (uid: string): void => {};
  @Event onOpenQuickPreview: (uid: string) => void = (uid: string): void => {};
  @Event onShowBrowser: () => void = (): void => {};

  @Builder
  private titleContent() {
    ResultsTitleContent({ discover: this.discover, settings: this.settings, peeking: this.peeking,
      filtersOpen: this.filtersOpen, onOpenFilters: (): void => { this.onOpenFilters(); } })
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

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        DiscoverScreen({ discover: this.discover, settings: this.settings, device: this.device,
          page: 'results', browserOpen: false, filtersOpen: this.filtersOpen,
          onFiltersDismiss: (): void => { this.onFiltersDismiss(); },
          onOpenPreview: (uid: string): void => { this.onOpenPreview(uid); },
          onOpenQuickPreview: (uid: string): void => { this.onOpenQuickPreview(uid); } })
        if (!this.peeking && this.discover.scrolled) {
          ToTopButton({ mirror: this.device.gripLeft(), sideSpace: shellToTopSideInset(shellMetrics()),
            bottomSpace: (this.discover.selectedTotal > 0 ? 0 : SCREEN_INSETS.safeBottom) + Space.s8,
            glass: this.plan.titleMaterial,
            onTap: (): void => { this.discover.scrollToTop(); } })
        }
        if (!this.peeking && this.device.gripChipVisible()) {
          Column() { GripChip({ device: this.device }) }
            .width('100%').padding({ left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
              right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight),
              bottom: (this.discover.selectedTotal > 0 ? 0 : SCREEN_INSETS.safeBottom) + Space.s12 })
        }
        if (this.peeking) { PrivacyVeil({ device: this.device }) }
        if (!this.peeking) {
          DownloadReview({ discover: this.discover, active: this.currentDestination === ROUTE_RESULTS })
        }
      }.width('100%').height('100%')
    }
    .titleBar({ avoidLayoutSafeArea: false, enableComponentSafeArea: false,
      style: shellTitleStyle(this.plan, this.settings, this.peeking, true,
        -ScreenMetrics.topInsetForDestination()),
      content: { stackBuilder: (): void => { this.titleContent(); } } })
    .titleMode(HdsNavDestinationTitleMode.MINI)
    // HDS 需要直接接收 @Builder 引用；包装成回调会在模拟器上渲染出空工具栏。
    .toolbarConfiguration(this.resultsToolbar)
    .hideToolBar(this.peeking || this.discover.selectedTotal === 0)
    .bindToScrollable([this.discover.scrollController()])
    .onBackPressed((): boolean => {
      if (this.discover.reviewKind.length > 0) { this.discover.closeReview(); return true; }
      if (this.filtersOpen) { this.onFiltersDismiss(); return true; }
      this.onShowBrowser(); return true;
    })
    .width('100%').height('100%').backgroundColor(Palette.bg)
  }
}

@ComponentV2
export struct DiscoverPreviewDestination {
  @Require @Param discover: DiscoverViewModel;
  @Require @Param device: DeviceViewModel;
  @Require @Param panels: PreviewOverlayState;
  @Param foreground: boolean = true;
  @Param ids: string[] = [];
  @Param startId: string = '';
  @Param currentDestination: string = '';
  @Param peeking: boolean = false;
  @Event onClose: () => void = (): void => {};
  @Event onEdit: (id: string) => void = (id: string): void => {};
  @Event onSourcePage: () => void = (): void => {};

  build() {
    HdsNavDestination() {
      Stack() {
        DiscoverPreview({ panels: this.panels, foreground: this.foreground,
          discover: this.discover, ids: this.ids, startId: this.startId,
          onClose: (): void => { this.onClose(); },
          onEdit: (id: string): void => { this.onEdit(id); },
          onSourcePage: (): void => { this.onSourcePage(); } })
        if (this.peeking) { PrivacyVeil({ device: this.device }) }
        if (!this.peeking) {
          DownloadReview({ discover: this.discover,
            active: this.currentDestination === ROUTE_DISCOVER_PREVIEW })
        }
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .onBackPressed((): boolean => {
      if (this.discover.reviewKind.length > 0) { this.discover.closeReview(); return true; }
      if (this.panels.dismissTop()) { return true; }
      this.onClose(); return true;
    })
    .width('100%').height('100%').backgroundColor(Color.Black)
  }
}

@ComponentV2
export struct ViewerDestination {
  @Require @Param request: ViewerRequest;
  @Param active: boolean = true;
  @Event onBindBack: (handler: () => boolean) => void = (handler: () => boolean): void => {};
  @Event onClose: () => void = (): void => {};
  @Event onEdit: (id: string) => void = (id: string): void => {};
  @Local private viewerBack: () => boolean = (): boolean => false;

  build() {
    HdsNavDestination() {
      Viewer({ request: this.request, active: this.active,
        onBindBack: (handler: () => boolean): void => {
          this.viewerBack = handler;
          this.onBindBack(handler);
        },
        onClose: (): void => { this.onClose(); },
        onEdit: (id: string): void => { this.onEdit(id); } })
    }
    .hideTitleBar(true)
    .onBackPressed((): boolean => {
      if (!this.viewerBack()) { this.onClose(); }
      return true;
    })
    .width('100%').height('100%').backgroundColor(Color.Black)
  }
}

@ComponentV2
export struct EditorDestination {
  @Param editorId: string = '';
  @Event onBindBack: (handler: () => boolean) => void = (handler: () => boolean): void => {};
  @Event onClose: () => void = (): void => {};
  @Local private editorBack: () => boolean = (): boolean => true;

  build() {
    HdsNavDestination() {
      ImageEditor({ sourceId: this.editorId,
        onBindBack: (handler: () => boolean): void => {
          this.editorBack = handler;
          this.onBindBack(handler);
        },
        onClose: (): void => { this.onClose(); } })
    }
    .hideTitleBar(true)
    .onBackPressed((): boolean => { return this.editorBack(); })
    .width('100%').height('100%').backgroundColor(Palette.bg)
  }
}

@ComponentV2
export struct BatchPageDestination {
  @Require @Param discover: DiscoverViewModel;
  @Require @Param device: DeviceViewModel;
  @Require @Param settings: SettingsViewModel;
  @Require @Param plan: HdsShellPlan;
  @Param peeking: boolean = false;
  @Param active: boolean = false;
  @Event onOpenPreview: (picture: PictureItem, referer: string) => void =
    (picture: PictureItem, referer: string): void => {};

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

  build() {
    HdsNavDestination() {
      Stack() {
        BatchPagePanel({ discover: this.discover, active: this.active,
          onPreview: (picture: PictureItem, referer: string): void => {
            this.onOpenPreview(picture, referer);
          } })
        if (this.peeking) { PrivacyVeil({ device: this.device }) }
      }.width('100%').height('100%')
    }
    .titleBar({ avoidLayoutSafeArea: false, enableComponentSafeArea: true,
      style: shellTitleStyle(this.plan, this.settings, this.peeking),
      content: { title: {
        mainTitle: this.peeking ? $r('app.string.privacy_title_hidden')
          : this.discover.batchHandling ? '网页处理' : '批量链接',
        subTitle: this.peeking ? '' : this.discover.batchHandling ? '登录或验证后返回重试'
          : '每行一条链接，解析后选择要下载的图片'
      } } })
    .toolbarConfiguration(this.batchToolbar)
    .hideToolBar(this.peeking || this.discover.batchStage !== 'review' || this.discover.batchHandling)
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
