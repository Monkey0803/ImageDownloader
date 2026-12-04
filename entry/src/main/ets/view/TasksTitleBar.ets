import { TasksViewModel } from '../viewmodel/TasksViewModel';
import { SettingsViewModel } from '../viewmodel/SettingsViewModel';
import { Control, Palette, Space } from '../theme/Tokens';
import { SCREEN_INSETS, ScreenMetrics } from '../theme/Metrics';
import { AppMenu } from './AppMenu';
import { AppSearch } from './AppSearch';
import { SettingSelect } from './Widgets';
import { Glyph } from './Icons';
import { MenuItemSpec, MenuSpec } from './MenuSpec';

/** Search and actions hosted in the fixed HDS MINI stack slot. */
@ComponentV2
export struct TasksTitleBar {
  @Require @Param tasks: TasksViewModel;
  @Require @Param settings: SettingsViewModel;

  private clearMenuSpec(): MenuSpec {
    return new MenuSpec([
      new MenuItemSpec('float', this.tasks.floatActive() ? '关闭后台进度浮窗' : '打开后台进度浮窗',
        (): void => { this.tasks.toggleFloat(); }).withIcon('list'),
      new MenuItemSpec('clean-finished', '清理已完成与已取消', (): void => {
        this.tasks.clearFinished();
      }).withIcon('xCircle').withEnabled(this.tasks.cleanableCount() > 0),
      new MenuItemSpec('clear-all', '清空全部任务记录', (): void => {
        this.tasks.confirmClearTasks();
      }).withIcon('archive').withEnabled(this.tasks.hideableCount() > 0)
    ]);
  }

  @Builder
  private clearMenu() {
    AppMenu(this.clearMenuSpec());
  }

  build() {
    Row({ space: Space.s8 }) {
      Column() {
        AppSearch({ text: this.tasks.query, placeholder: '搜索文件名', inputId: 'task-search',
          useImmersiveMaterial: this.settings.lightEffect && this.settings.materialType !== 'none',
          onChange: (value: string): void => { this.tasks.setQuery(value); } })
      }.layoutWeight(1)
      if (this.tasks.downloads.length > 0 || this.tasks.batches.length > 0) {
        Button({ type: ButtonType.Circle }) {
          Glyph({ glyph: 'list', glyphSize: Control.icon, glyphTone: Palette.fontPrimary })
        }
        .width(Control.iconButton).height(Control.iconButton).padding(0).backgroundColor(Color.Transparent)
        .accessibilityText('更多任务操作')
        .bindMenu(this.clearMenu(), { placement: Placement.BottomRight })
      }
    }
    .width('100%').height(ScreenMetrics.hdsMainTitleHeight())
    .padding({ left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
      right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight) })
    .alignItems(VerticalAlign.Center)
  }
}

/** Source picker occupies the HDS title's bottomBuilder when multiple sources exist. */
@ComponentV2
export struct TasksSourceFilter {
  @Require @Param tasks: TasksViewModel;

  build() {
    Row() {
      SettingSelect({
        options: this.tasks.collectionOptions,
        selectedIndex: this.tasks.selectedCollectionIndex,
        label: this.tasks.selectedCollection()?.name ?? '全部来源',
        onPick: (index: number): void => {
          this.getUIContext().getFocusController().clearFocus();
          this.tasks.setCollectionFilter(index === 0 ? '*' : this.tasks.collections[index - 1].id);
        }
      })
    }
    .width('100%')
    .height(ScreenMetrics.taskSourceHeaderHeight())
    .padding({ left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
      right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight), top: Space.s8, bottom: Space.s8 })
    .alignItems(VerticalAlign.Center)
  }
}
