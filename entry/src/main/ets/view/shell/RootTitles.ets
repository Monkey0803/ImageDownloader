import { DiscoverViewModel } from '../../viewmodel/DiscoverViewModel';
import { LibraryViewModel } from '../../viewmodel/LibraryViewModel';
import { SettingsViewModel } from '../../viewmodel/SettingsViewModel';
import { TasksViewModel } from '../../viewmodel/TasksViewModel';
import { TAB_DISCOVER, TAB_LIBRARY, TAB_TASKS } from '../../model/Navigation';
import { Control, Font, Palette, Radius, Space } from '../../theme/Tokens';
import { SCREEN_INSETS, ScreenMetrics } from '../../theme/Metrics';
import { MaterialController } from '../../service/MaterialController';
import { AppSearch } from '../AppSearch';
import { TasksTitleBar } from '../TasksTitleBar';
import { IconButton, PillButton } from '../Widgets';

/**
 * 壳层标题内容：根主标题（图库搜索行 / 设置标题 / 任务标题）与结果页标题。
 *
 * 它们由 HDS 的 `stackBuilder` 承载，必须留在壳层绘制；抽成组件后 ShellRoot 的构建槽
 * 只保留一行调用，不再把搜索框、筛选按钮和防窥标题混在导航配置里。
 */

/** 根页主标题槽：发现页的地址栏由 ShellOverlays 单独浮层绘制，这里只处理任务 / 图库 / 设置。 */
@ComponentV2
export struct RootMainTitle {
  @Param tab: number = TAB_DISCOVER;
  @Param peeking: boolean = false;
  @Require @Param tasks: TasksViewModel;
  @Require @Param library: LibraryViewModel;
  @Require @Param settings: SettingsViewModel;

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
  private settingsTitle() {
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

  build() {
    if (this.peeking) {
      Text($r('app.string.privacy_title_hidden')).fontSize(Font.title).lineHeight(Font.titleLine)
        .fontColor(Palette.fontPrimary).width('100%')
        .height(ScreenMetrics.hdsMainTitleHeight())
        .padding({ left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
          right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight) })
    } else if (this.tab === TAB_TASKS) {
      TasksTitleBar({ tasks: this.tasks, settings: this.settings })
    } else if (this.tab === TAB_LIBRARY) {
      this.librarySearchRow()
    } else {
      this.settingsTitle()
    }
  }
}

/** 结果页标题：搜索、全选/反选与筛选入口。 */
@ComponentV2
export struct ResultsTitleContent {
  @Require @Param discover: DiscoverViewModel;
  @Require @Param settings: SettingsViewModel;
  @Param peeking: boolean = false;
  @Param filtersOpen: boolean = false;
  @Event onOpenFilters: () => void = (): void => {};

  build() {
    Row() {
      if (this.peeking) {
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
            tone: this.filtersOpen || this.discover.hasFilters() ? Palette.brand : Palette.fontPrimary,
            accessibilityLabel: '更多筛选',
            onAction: (): void => {
              this.getUIContext().getFocusController().clearFocus();
              this.onOpenFilters();
            } })
        }.width('100%').alignItems(VerticalAlign.Center)
      }
    }
    .width('100%').height(ScreenMetrics.hdsMainTitleHeight())
    .alignItems(VerticalAlign.Center)
    .padding({ left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft) + Control.iconButton + Space.s12,
      right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight) })
  }
}
