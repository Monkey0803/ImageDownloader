import { TasksViewModel } from '../viewmodel/TasksViewModel';
import { SettingsViewModel } from '../viewmodel/SettingsViewModel';
import { MaterialController } from '../service/MaterialController';
import { Font, Layout, Palette, Radius, Space } from '../theme/Tokens';
import { SCREEN_INSETS, ScreenMetrics } from '../theme/Metrics';
import { AppMenu } from './AppMenu';
import { MenuItemSpec, MenuSpec } from './MenuSpec';

/** Task title and actions hosted by the root HdsNavigation title bar. */
@ComponentV2
export struct TasksTitleBar {
  @Require @Param tasks: TasksViewModel;
  @Require @Param settings: SettingsViewModel;

  private actionMaterialOn(): boolean {
    return this.settings.lightEffect && this.settings.materialType !== 'none';
  }

  private clearMenuSpec(): MenuSpec {
    return new MenuSpec([
      new MenuItemSpec('clean-finished', '清理已完成与已取消', (): void => {
        this.tasks.clearFinished();
      }).withIcon('xCircle').withEnabled(this.tasks.cleanableCount() > 0),
      new MenuItemSpec('clear-all', '清空全部下载记录', (): void => {
        this.tasks.confirmClearAll();
      }).withIcon('trash').markDanger()
    ]);
  }

  @Builder
  private clearMenu() {
    AppMenu(this.clearMenuSpec());
  }

  build() {
    Row({ space: Space.s12 }) {
      Column() {
        Text('任务').fontSize(Font.body).fontWeight(FontWeight.Bold).fontColor(Palette.fontPrimary)
        if (!this.tasks.searching) {
          Text(this.tasks.caption()).fontSize(Font.caption).fontColor(Palette.fontSecondary)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (!this.tasks.isEmpty() || this.tasks.searching) {
        Row() {
          Text(this.tasks.searching ? '取消搜索' : '搜索')
            .fontSize(Font.aux).fontColor(Palette.fontPrimary)
        }
        .height(36).padding({ left: Space.s12, right: Space.s12 })
        .borderRadius(Radius.full)
        .systemMaterial(MaterialController.segmentMaterial(this.actionMaterialOn()))
        .onClick((): void => { this.tasks.toggleSearch(); })
      }
      if (this.tasks.downloads.length > 0 || this.tasks.batches.length > 0) {
        Row() {
          Text(this.tasks.floatActive() ? '关闭浮窗' : '浮窗')
            .fontSize(Font.aux).fontColor(Palette.fontPrimary)
        }
        .height(36).padding({ left: Space.s12, right: Space.s12 })
        .borderRadius(Radius.full)
        .systemMaterial(MaterialController.segmentMaterial(this.actionMaterialOn()))
        .accessibilityText(this.tasks.floatActive() ? '关闭后台进度浮窗' : '打开后台进度浮窗')
        .onClick((): void => { this.tasks.toggleFloat(); })
      }
      if (this.tasks.downloads.length > 0 || this.tasks.batches.length > 0) {
        Row() {
          Text('清空').fontSize(Font.aux).fontColor(Palette.fontPrimary)
        }
        .height(36).padding({ left: Space.s12, right: Space.s12 })
        .borderRadius(Radius.full)
        .systemMaterial(MaterialController.segmentMaterial(this.actionMaterialOn()))
        .bindMenu(this.clearMenu(), { placement: Placement.BottomRight })
      }
    }
    .width('100%').height(Layout.tbLayerNormal)
    .padding({ left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
      right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight) })
    .alignItems(VerticalAlign.Center)
  }
}
