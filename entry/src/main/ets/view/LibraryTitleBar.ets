/* Adaptive controls hosted in the native Navigation custom-title material region. */
import { LibraryViewModel } from '../viewmodel/LibraryViewModel';
import { SettingsViewModel } from '../viewmodel/SettingsViewModel';
import { Control, Font, Palette, Radius, Space } from '../theme/Tokens';
import { SCREEN_INSETS, ScreenMetrics } from '../theme/Metrics';
import { IconButton, LIBRARY_LABELS } from './Widgets';
import { AppSearch } from './AppSearch';
import { AppSegmentButton, segmentCapsuleWidth } from './AppSegmentButton';
import { LIBRARY_IMAGES, LIBRARY_ZIPS } from '../model/Navigation';

@ComponentV2
export struct LibraryTitleBar {
  @Require @Param library: LibraryViewModel;
  @Require @Param settings: SettingsViewModel;

  @Builder
  private searchPill() {
    AppSearch({
      placeholder: this.library.isZips() ? '搜索压缩包' : '搜索图片',
      text: this.library.query,
      useImmersiveMaterial: this.settings.lightEffect && this.settings.materialType !== 'none',
      onChange: (value: string): void => { this.library.setQuery(value); }
    })
  }

  /** 布局开关：图片段切网格形态，压缩包段这一位让给「导入」。 */
  @Builder
  private leadingAction() {
    if (this.library.isZips()) {
      IconButton({ glyph: 'plus', diameter: 40, accessibilityLabel: '导入压缩包',
        onAction: (): void => { this.library.importZip(); } })
    } else {
      IconButton({ glyph: this.library.squareTiles() ? 'grid' : 'image', diameter: 40,
        accessibilityLabel: this.library.squareTiles() ? '切换为瀑布流' : '切换为三列方形',
        onAction: (): void => { this.library.toggleGridStyle(); } })
    }
  }

  @Builder
  private filterAction() {
    Stack({ alignContent: Alignment.TopEnd }) {
      IconButton({ glyph: 'sliders', diameter: 40,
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

  build() {
    Column({ space: Space.s8 }) {
      // 图片 / 压缩包：共享的 AppSegmentButton（内部是 CapsuleSegmentButtonV2），
      // 背景板材质由 config.material 决定 —— 用户关了光感或选了「无材质效果」，
      // 或本机不支持沉浸式材质时，它都会退回不透明胶囊。
      Row({ space: Space.s8 }) {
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
        this.leadingAction()
        this.filterAction()
      }
      .width('100%')
      .constraintSize({ minHeight: ScreenMetrics.libraryControlsHeight() })
      .alignItems(VerticalAlign.Center)

      this.searchPill()
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({
      left: ScreenMetrics.sideInset(SCREEN_INSETS.safeLeft),
      right: ScreenMetrics.sideInset(SCREEN_INSETS.safeRight)
    })
  }
}
