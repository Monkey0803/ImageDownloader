import { TAB_DISCOVER, TAB_LIBRARY } from '../../model/Navigation';
import { ShellViewModel } from '../../viewmodel/ShellViewModel';
import { Font, Layout, Palette } from '../../theme/Tokens';
import { SCREEN_INSETS } from '../../theme/Metrics';
import { AppSheet } from '../AppSheet';
import { BrowserLibrarySheet } from '../BrowserLibrarySheet';
import { DiscoverTitleBar } from '../DiscoverTitleBar';
import { RenameDialog } from '../Widgets';
import { ToTopButton } from './Chrome';

/**
 * 根栏目内容之外的浮层：发现页地址栏、返回顶部与底部浏览/改名面板。
 *
 * 这些层必须画在滚动内容之外；本组件放在 HdsTabs 同一层满屏 Stack 中，
 * 保持原来 Index.build 的先后顺序与定位方式。
 */
@ComponentV2
export struct ShellOverlays {
  @Require @Param shell: ShellViewModel;

  @Builder
  private discoverTitleContent() {
    DiscoverTitleBar({ discover: this.shell.discover, browserOpen: this.shell.browserOpen,
      onOpenBrowser: (): void => { this.shell.showBrowser(); this.shell.discover.resumeBrowser(); } })
  }

  @Builder
  private activeSheetContent() {
    if (this.shell.currentTab === TAB_LIBRARY && this.shell.library.renameId.length > 0) {
      RenameDialog({ heading: '重命名压缩包', initial: this.shell.library.renameName,
        onSave: (name: string): void => { this.shell.library.applyZipRename(name); },
        onClose: (): void => { this.shell.library.cancelRename(); } })
    } else {
      BrowserLibrarySheet({ discover: this.shell.discover,
        onClose: (): void => { this.shell.discover.browserPanel = ''; } })
    }
  }

  build() {
    Stack() {
      if (!this.shell.previewOpen && this.shell.currentTab === TAB_DISCOVER) {
        // Discover retains its existing address-bar overlay; other tabs use the native title region.
        Column() {
          if (this.shell.device.peeking) {
            Text($r('app.string.privacy_title_hidden')).fontSize(Font.title)
              .fontColor(Palette.fontPrimary).width('100%')
          } else { this.discoverTitleContent() }
        }
          .width('100%').height(this.shell.rootHeaderHeight() + SCREEN_INSETS.safeTop)
          .padding({ top: SCREEN_INSETS.safeTop + Layout.tbTitlePad, bottom: Layout.tbTitlePad })
          .backgroundColor(Palette.bg).position({ x: 0, y: 0 })
      }

      if (!this.shell.device.peeking && this.shell.topVisible()
        && !(this.shell.currentTab === TAB_LIBRARY && this.shell.library.selecting)) {
        ToTopButton({
          mirror: this.shell.device.gripLeft(),
          sideSpace: this.shell.toTopSideInset(),
          bottomSpace: this.shell.toTopBottomInset(),
          glass: this.shell.shellPlan().tabMaterial,
          onTap: (): void => { this.shell.scrollToTop(); }
        })
      }

      AppSheet({
        visible: !this.shell.device.peeking && ((this.shell.currentTab === TAB_DISCOVER
          && this.shell.browserOpen && this.shell.discover.browserPanel.length > 0)
          || (this.shell.currentTab === TAB_LIBRARY && this.shell.library.renameId.length > 0)),
        initialSize: this.shell.library.renameId.length > 0
          ? SheetSize.FIT_CONTENT : this.shell.browserSheetHeight(),
        onDismiss: (): void => {
          this.shell.discover.browserPanel = '';
          this.shell.library.cancelRename();
        }
      }) {
        this.activeSheetContent()
      }
    }
    .width('100%').height('100%')
    .hitTestBehavior(HitTestMode.Transparent)
  }
}
