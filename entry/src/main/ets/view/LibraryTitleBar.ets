/* 图库分段行 + 吸顶分组：放在 HDS bottomBuilder，搜索与图标操作在主标题行。 */
import { LibraryViewModel } from '../viewmodel/LibraryViewModel';
import { SettingsViewModel } from '../viewmodel/SettingsViewModel';
import { Font, Palette, Space } from '../theme/Tokens';
import { SCREEN_INSETS, ScreenMetrics } from '../theme/Metrics';
import { LIBRARY_LABELS } from './Widgets';
import { AppSegmentButton, segmentCapsuleWidth } from './AppSegmentButton';
import { LIBRARY_IMAGES, LIBRARY_ZIPS } from '../model/Navigation';

@ComponentV2
export struct LibraryTitleBar {
  @Require @Param library: LibraryViewModel;
  @Require @Param settings: SettingsViewModel;

  build() {
    Column({ space: Space.s8 }) {
      // 图片 / 压缩包：共享的 AppSegmentButton（内部是 CapsuleSegmentButtonV2），
      // 背景板材质由 config.material 决定 —— 用户关了光感或选了「无材质效果」，
      // 或本机不支持沉浸式材质时，它都会退回不透明胶囊。
      Row() {
        Column() {
          AppSegmentButton({
            labels: LIBRARY_LABELS,
            selectedIndex: this.library.segment === LIBRARY_ZIPS ? 1 : 0,
            config: {
              dense: true,
              material: this.settings.lightEffect && this.settings.materialType !== 'none',
              width: segmentCapsuleWidth(LIBRARY_LABELS, Font.aux, Space.s12)
            },
            onSelectedIndexChange: (index: number): void => {
              this.library.setSegment(index === 1 ? LIBRARY_ZIPS : LIBRARY_IMAGES);
            }
          })
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .constraintSize({ minHeight: ScreenMetrics.libraryControlsHeight() })
      .alignItems(VerticalAlign.Center)

      // 吸顶分组：透明底，直接落在 HDS 标题栏的沉浸材质上。
      if (this.library.stickyGroup.length > 0 && !this.library.selecting) {
        Text(this.library.stickyGroup)
          .fontSize(Font.caption)
          .lineHeight(Font.captionLine)
          .fontWeight(FontWeight.Bold)
          .fontColor(Palette.fontSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({
      left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
      right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight)
    })
  }
}
