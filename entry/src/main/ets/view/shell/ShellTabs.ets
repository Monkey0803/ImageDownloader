import { BlurStrategy, HdsTabs } from '@kit.UIDesignKit';
import { PREVIEW_LIFECYCLE } from '../../model/PreviewLifecycle';
import { TAB_DISCOVER, TAB_LIBRARY, TAB_SETTINGS, TAB_TASKS } from '../../model/Navigation';
import { DownloadStore } from '../../service/DownloadStore';
import { ShellViewModel } from '../../viewmodel/ShellViewModel';
import { Control, Font, Palette, Space } from '../../theme/Tokens';
import { ScreenMetrics } from '../../theme/Metrics';
import { shellTabsStyle } from './ShellStyle';
import { Glyph } from '../Icons';
import { TABS, TabItem } from '../Widgets';
import { DiscoverScreen } from '../screens/DiscoverScreen';
import { TasksScreen } from '../screens/TasksScreen';
import { LibraryScreen } from '../screens/LibraryScreen';
import { SettingsScreen } from '../screens/SettingsScreen';
import { PrivacyVeil } from './Chrome';
import { DownloadReview } from './DownloadReview';

/**
 * 四个主栏目的 HdsTabs 内容。
 *
 * 只从 ShellViewModel 读状态并转发事件；页面组件、防窥遮罩、下载确认面板与页签标签
 * 都保持原 Index.build 中的层级和参数。
 */
@ComponentV2
export struct ShellTabs {
  @Require @Param shell: ShellViewModel;

  @Builder
  private tabLabel(item: TabItem, index: number) {
    Column({ space: Space.s2 }) {
      Stack({ alignContent: Alignment.Center }) {
        Glyph({ glyph: item.glyph, glyphSize: Control.icon,
          glyphWeight: this.shell.currentTab === index ? 2 : 1.7,
          glyphTone: this.shell.currentTab === index ? Palette.tabSelected : Palette.fontPrimary })
      }.width(26).height(26)
      Text(item.label).fontSize(Font.tab).lineHeight(Font.captionLine)
        .fontColor(this.shell.currentTab === index ? Palette.tabSelected : Palette.fontPrimary)
    }
    .width('100%').height(ScreenMetrics.navHeight())
    // SDK 26.0.0 的 floating 背景不响应 barBackgroundColor；原标签填充拼成实色胶囊。
    .backgroundColor(this.shell.shellPlan().tabMaterial ? Color.Transparent : Palette.card)
    .borderRadius({ topLeft: index === TAB_DISCOVER ? ScreenMetrics.navHeight() / 2 : 0,
      bottomLeft: index === TAB_DISCOVER ? ScreenMetrics.navHeight() / 2 : 0,
      topRight: index === TAB_SETTINGS ? ScreenMetrics.navHeight() / 2 : 0,
      bottomRight: index === TAB_SETTINGS ? ScreenMetrics.navHeight() / 2 : 0 })
    .clip(false)
    .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    .onClick((): void => { this.shell.selectTab(index); })
    .accessibilityText(item.label).accessibilitySelected(this.shell.currentTab === index)
  }

  build() {
    HdsTabs({ controller: this.shell.tabs }) {
      TabContent() {
        Stack() {
          DiscoverScreen({ discover: this.shell.discover, settings: this.shell.settings, device: this.shell.device,
            page: 'browser', browserOpen: true,
            completionNotice: this.shell.inlineNotice() && !this.shell.noticeHidden()
              ? this.shell.notice.text : '',
            onNoticeAction: (): void => { this.shell.takeNoticeAction(); },
            onNoticeDismiss: (): void => { this.shell.notice.dismiss(); },
            onShowResults: (): void => { this.shell.showResults(); },
            onOpenPreview: (uid: string): void => { this.shell.openDiscoverPreview(uid); },
            onOpenQuickPreview: (uid: string): void => { this.shell.openQuickDiscoverPreview(uid); } })
          if (this.shell.device.peeking) { PrivacyVeil({ device: this.shell.device }) }
          if (!this.shell.device.peeking) {
            DownloadReview({ discover: this.shell.discover,
              active: this.shell.currentTab === TAB_DISCOVER && this.shell.currentDestination.length === 0 })
          }
        }.width('100%').height('100%')
      }.tabBar(this.tabLabel(TABS[TAB_DISCOVER], TAB_DISCOVER))
      TabContent() {
        Stack() {
          TasksScreen({ tasks: this.shell.tasks,
            completionNotice: this.shell.inlineNotice() && !this.shell.noticeHidden()
              ? this.shell.notice.text : '',
            onNoticeAction: (): void => { this.shell.takeNoticeAction(); },
            onNoticeDismiss: (): void => { this.shell.notice.dismiss(); },
            autoplay: this.shell.settings.galleryAutoplay,
            active: this.shell.currentTab === TAB_TASKS,
            foreground: this.shell.pageVisible && PREVIEW_LIFECYCLE.foreground })
          if (this.shell.device.peeking) { PrivacyVeil({ device: this.shell.device }) }
        }.width('100%').height('100%')
      }
        .tabBar(this.tabLabel(TABS[TAB_TASKS], TAB_TASKS))
      TabContent() {
        Stack() {
          LibraryScreen({ library: this.shell.library, active: this.shell.currentTab === TAB_LIBRARY,
            autoplay: this.shell.settings.galleryAutoplay,
            foreground: this.shell.pageVisible && PREVIEW_LIFECYCLE.foreground })
          if (this.shell.device.peeking) { PrivacyVeil({ device: this.shell.device }) }
        }.width('100%').height('100%')
      }.tabBar(this.tabLabel(TABS[TAB_LIBRARY], TAB_LIBRARY))
      TabContent() {
        Stack() {
          SettingsScreen({ settings: this.shell.settings, device: this.shell.device,
            tasks: this.shell.tasks, discover: this.shell.discover, scroller: this.shell.settingsScroller,
            refreshRevision: this.shell.settingsRevision,
            onOpen: (route: string): void => { this.shell.openSettingsRoute(route); } })
          if (this.shell.device.peeking) { PrivacyVeil({ device: this.shell.device }) }
        }.width('100%').height('100%')
      }
        .tabBar(this.tabLabel(TABS[TAB_SETTINGS], TAB_SETTINGS))
    }
    .barOverlap(true).vertical(false).barPosition(BarPosition.End)
    .scrollable(false).animationDuration(0)
    .barHeight(this.shell.shellPlan().showTabs ? ScreenMetrics.navHeight() : 0)
    .barFloatingStyle(shellTabsStyle(this.shell.shellPlan(), this.shell.settings,
      DownloadStore.gripEnabled, ScreenMetrics.tabBarWidth(), ScreenMetrics.tabSideMargin()))
    .blurStrategy(this.shell.shellPlan().tabMaterial ? BlurStrategy.ADAPTIVE : BlurStrategy.DISABLE)
    .barBackgroundColor(this.shell.shellPlan().tabMaterial ? Color.Transparent : Palette.card)
    .onChange((index: number): void => { this.shell.selectTab(index, true); })
    .onAppear((): void => {
      this.shell.tabsReady = true;
      this.shell.tabs.changeIndex(this.shell.currentTab);
    })
    .width('100%').height('100%')
  }
}
