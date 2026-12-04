/* 任务状态分段行：放在 HDS bottomBuilder，与图库「图片 / 压缩包」共用 AppSegmentButton。 */
import { TASK_STATUS_IDS, TASK_STATUS_LABELS, TasksViewModel } from '../viewmodel/TasksViewModel';
import { SettingsViewModel } from '../viewmodel/SettingsViewModel';
import { Space } from '../theme/Tokens';
import { SCREEN_INSETS, ScreenMetrics } from '../theme/Metrics';
import { AppSegmentButton } from './AppSegmentButton';

/** 五档状态筛选：静态标签保证原生分段只在选择变化时更新。 */
@ComponentV2
export struct TasksFilterBar {
  @Require @Param tasks: TasksViewModel;
  @Require @Param settings: SettingsViewModel;

  private selectedIndex(): number {
    const index: number = TASK_STATUS_IDS.indexOf(this.tasks.statusFilter);
    return index < 0 ? 0 : index;
  }

  private materialOn(): boolean {
    return this.settings.lightEffect && this.settings.materialType !== 'none';
  }

  build() {
    Column() {
      Row() {
        Column() {
          AppSegmentButton({
            labels: TASK_STATUS_LABELS,
            selectedIndex: this.selectedIndex(),
            config: {
              // 五项按规范使用 compact 档全宽等分；窄屏或大字号放不下时由组件降级为下拉。
              compact: true,
              material: this.materialOn(),
              width: '100%'
            },
            onSelectedIndexChange: (index: number): void => {
              this.tasks.setStatusFilter(TASK_STATUS_IDS[index]);
            }
          })
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height(ScreenMetrics.tasksFilterHeight())
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding({
      top: Space.s8,
      left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
      right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight)
    })
    .alignItems(HorizontalAlign.Start)
  }
}
