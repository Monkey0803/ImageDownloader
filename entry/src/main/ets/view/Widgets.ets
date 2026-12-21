import { uiMotion } from '../service/UiMotionController';
/*
 * Widgets.ets — the prototype's presentational shell components.
 *
 * Ported from designs/image-downloader-ui/ui.jsx. Each struct owns the styling
 * of one component in the design; the screens compose them and own the data.
 */

import { TransparentGlass } from '../theme/TransparentGlass';
import { MaterialController } from '../service/MaterialController';
import { LIBRARY_IMAGES, LIBRARY_ZIPS } from '../model/Navigation';
import { Control, Font, Layout, Motion, Palette, Radius, Shadow, Space } from '../theme/Tokens';
import { Glyph } from './Icons';
import { ScreenMetrics, SCREEN_INSETS } from '../theme/Metrics';
import { ResponsiveLayout } from '../util/ResponsiveLayout';

/** One option of a segmented control. */
export interface SegmentOption {
  value: string;
  label: string;
}

/** One entry of the bottom tab bar. */
export interface TabItem {
  key: string;
  label: string;
  glyph: string;
}

/**
 * 底部页签，**顺序必须与 `model/Navigation.ets` 的 TAB_* 下标一一对应**。
 *
 * `active` / `onSelect` / `badge` 传的都是下标，所以这里的第 i 项就是第 i 个页签内容；
 * 页签增减时两处要一起改（HDS 页签按该数组生成，保证标签和内容下标一致）。
 */
export const TABS: TabItem[] = [
  { key: 'discover', label: '发现', glyph: 'compass' },
  { key: 'tasks', label: '任务', glyph: 'list' },
  { key: 'library', label: '图库', glyph: 'image' },
  { key: 'settings', label: '设置', glyph: 'settings' }
];

/**
 * The two kinds of finished files the 图库 tab lists.
 *
 * 取值直接引用 `model/Navigation.ets` 的常量：这两个字符串同时是「状态里的分段值」和
 * 「控件的选项值」，分开写一份就会出现「点得动但筛不出来」这种不报错的错。
 */
export const LIBRARY_OPTIONS: SegmentOption[] = [
  { value: LIBRARY_IMAGES, label: '图片' },
  { value: LIBRARY_ZIPS, label: '压缩包' }
];

export const MODE_OPTIONS: SegmentOption[] = [
  { value: 'single', label: '单张' },
  { value: 'zip', label: 'ZIP' }
];

/** 分段控件只吃文案；都从上面的选项表派生，选项名不会出现第二份。 */
export const LIBRARY_LABELS: string[] = LIBRARY_OPTIONS.map((option: SegmentOption): string => option.label);
export const MODE_LABELS: string[] = MODE_OPTIONS.map((option: SegmentOption): string => option.label);

/** 来源分组菜单项：单行长英文按字符省略，使用菜单项的完整文字区域。 */
class SourceMenuItemModifier implements ContentModifier<MenuItemConfiguration> {
  applyContent(): WrappedBuilder<[MenuItemConfiguration]> {
    return wrapBuilder(sourceMenuItem);
  }
}

@Builder
function sourceMenuItem(item: MenuItemConfiguration) {
  Row() {
    Text(item.value)
      .fontSize(Font.body)
      .fontColor(item.selected ? Palette.brand : Palette.fontPrimary)
      .maxLines(1)
      .wordBreak(WordBreak.BREAK_ALL)
      .textOverflow({ overflow: TextOverflow.Ellipsis })
      .layoutWeight(1)
  }
  .width('100%')
  .constraintSize({ minHeight: Control.row })
  .padding({ left: Space.s12, right: Space.s12 })
  .backgroundColor(item.selected ? Palette.selectOnBg : Color.Transparent)
  .borderRadius(Radius.r8)
  .accessibilityText(item.value.toString())
  .onClick((): void => { item.triggerSelect(item.index, item.value.toString()); })
}

export const SOURCE_MENU_ITEM_MODIFIER: ContentModifier<MenuItemConfiguration> = new SourceMenuItemModifier();

/**
 * 设置行右侧的「当前值 + 下拉」控件：收起时是一枚显示当前档位的胶囊，点开是选项菜单。
 *
 * 用 @Prop 而不是普通入参，也不是 `@Builder` 传值：ArkUI V1 不会把父组件的新值刷进没有
 * 装饰器的成员，`@Builder` 按值传参同样不刷新——而档位/类型是会变的，见 AGENT.md 的坑 3。
 */
@ComponentV2
export struct SettingSelect {
  @Param options: SelectOption[] = [];
  @Param selectedIndex: number = 0;
  /** 收起时显示的文字，取当前档位的界面名。 */
  @Param label: string = '';
  /** 下拉菜单最大高度；0 沿用系统默认值。 */
  @Param menuMaxHeight: number = 0;
  /** 固定收起宽度；0 时按内容自适应。 */
  @Param selectWidth: number = 0;
  /** 下拉菜单宽度模式；未设置时沿用系统默认行为。 */
  @Param menuWidthMode: OptionWidthMode | undefined = undefined;
  /** 自定义菜单项内容；仅用于需要完整利用菜单文字区域的下拉控件。 */
  @Param menuItemModifier: ContentModifier<MenuItemConfiguration> | undefined = undefined;
  /**
   * 是否使用组件级沉浸材质。
   *
   * 官方限制：只有 Navigation / NavDestination 标题栏、底部 TabBar 与系统弹层等有效区域会渲染，
   * 普通内容区传 true 也没有视觉效果。所以只在标题栏实例传 true，其余调用方保持 false。
   */
  @Param useImmersiveMaterial: boolean = false;
  /**
   * 强制这个控件重建一次的版本号，默认 0 就是「不用」。
   *
   * 原生 `Select` 被用户点选后会自己改显示的文字。如果父组件最后**没有接受**这次选择
   * （「下载位置 → 自定义目录」在选择器里被取消就是这种情况），只改状态是刷不回去的：
   * 传进来的 label 和上一次完全相同，胶囊就一直停在用户点过的那一项上
   * （模拟器实测：说明文字已经回到「应用文件 · 图片与压缩包分开存放」，胶囊却写着「自定义目录」）。
   *
   * **它必须真的出现在 `build()` 里**：ArkUI V1 是按「哪个元素读了哪个状态变量」来标记脏元素的，
   * 没人读的 `@Prop` 变化不会重跑 build —— 原来这个字段只在 `build()` 外面被声明和赋值，
   * 门面上的「重建」因此完全没发生（这一条是这次实测纠正的）。
   *
   * 下面用「奇偶两个 `if` 分支」来真正换掉节点：分支切换时 ArkUI 销毁旧 `Select`、建一个新的，
   * `value(label)` 于是在新节点上重新落回已提交的档位。两条分支共用同一个 `@Builder`，没有重复代码。
   * （试过 `.key('...' + revision)`：效果一样，但编译器会 Warn「'key' can only be used for testing
   * directories」—— 那是给测试框架定位节点用的 API，不适合放在生产路径上。）
   */
  @Param revision: number = 0;
  @Event onPick: (index: number) => void = () => {
  };

  /** 材质真正生效才把背板让给系统；关闭、无材质或设备不支持时保持语义实色。 */
  private materialOn(): boolean {
    return this.useImmersiveMaterial && MaterialController.uiActive(true)
      && MaterialController.glassMaterial(true) !== undefined;
  }

  @Builder
  private control() {
    Select(this.options)
      .selected(this.selectedIndex)
      .value(this.label)
      .width(this.selectWidth > 0 ? this.selectWidth : undefined)
      .font({ size: Font.body, weight: FontWeight.Medium })
      .controlSize(ControlSize.SMALL)
      .height(ScreenMetrics.settingSelectHeight())
      .padding({ left: Space.s12, right: Space.s12, top: Space.s4, bottom: Space.s4 })
      .fontColor(this.materialOn() ? $r('sys.color.font_primary') : Palette.fontPrimary)
      .selectedOptionFont({ size: Font.body, weight: FontWeight.Medium })
      .selectedOptionFontColor(Palette.brand)
      .selectedOptionBgColor(Palette.selectOnBg)
      .optionFont({ size: Font.body })
      .optionFontColor(Palette.fontPrimary)
      // 未选中项**不涂底色**，直接把菜单浮层透出来。
      //
      // 原来写的是 `Palette.card`：浅色下浮层是白的、卡片也是白的，看不出问题；深色下浮层
      // 会被弹窗的 elevation 提亮到 #2C2E30，而 card 是 #212223 —— 于是在浮层里印出一块块
      // 更深的选项块，行与行之间还夹着两条没盖住的浅线（模拟器实测）。透明才是浅色那种
      // 「一片底色、只有选中项有药丸」的观感。
      .optionBgColor(Color.Transparent)
      .optionWidth(this.menuWidthMode)
      .menuItemContentModifier(this.menuItemModifier)
      .optionHeight(this.menuMaxHeight)
      .menuBackgroundColor(Palette.card)
      .backgroundColor(this.materialOn() ? Color.Transparent : Palette.cardSunken)
      .borderRadius(Radius.r12)
      .systemMaterial(this.useImmersiveMaterial ? MaterialController.glassMaterial(true) : undefined)
      .onSelect((index: number): void => {
        this.onPick(index);
      })
  }

  build() {
    Column() {
      if (this.revision % 2 === 0) {
        this.control()
      } else {
        this.control()
      }
    }
  }
}

/** Floating circular icon button (the HarmonyOS title bar action). */
@ComponentV2
export struct IconButton {
  @Param glyph: string = 'dot';
  @Param accessibilityLabel: string = '';
  @Param glyphSize: number = 21;
  @Param tone: ResourceColor = $r('app.color.font_primary');
  @Param diameter: number = Control.iconButton;
  @Param active: boolean = true;
  /** No glass fill or shadow — used inside cards and dark overlays. */
  @Param plain: boolean = false;
  @Event onAction: () => void = () => {
  };

  build() {
    Button({ type: ButtonType.Circle }) {
      Glyph({ glyph: this.glyph, glyphSize: this.glyphSize, glyphTone: this.tone, glyphWeight: 1.7 })
    }
    .width(this.diameter)
    .height(this.diameter)
    .borderRadius(Radius.full)
    .backgroundColor(this.plain ? Color.Transparent : Palette.glassStrong)
    .padding(0)
    .enabled(this.active)
    .accessibilityText(this.accessibilityLabel.length > 0 ? this.accessibilityLabel : this.glyph)
    .onClick(() => {
      this.onAction();
    })
  }
}

/**
 * 常驻提示的内容行：图标 + 文案 + 可选动作 + 关闭。
 *
 * 表面（底色 / 圆角 / 阴影 / 沉浸光感材质）由承载它的系统 CustomDialog 容器渲染，
 * 这里**不能**再画底色或描边 —— 卡片自己涂一层白底会把弹窗容器上的 `systemMaterial`
 * 整块盖住（见 AGENT.md 坑 10）。成功语气用品牌蓝，红色只留给真正的失败。
 */
@ComponentV2
export struct PersistentNotice {
  /** 内嵌模式由自身绘制实色表面；浮窗模式仍由系统容器提供材质。 */
  @Param inline: boolean = false;
  @Param text: string = '';
  /** 可选的主动作（例如「查看」刚保存的图片）；空串表示只有关闭。 */
  @Param actionLabel: string = '';
  /**
   * 卡片宽度（vp）；0 表示撑满父容器。
   *
   * 弹窗容器在部分设备上「随内容宽」，百分比宽度会退化成 auto（卡片缩成内容宽并贴左），
   * 所以承载它的 `NoticeDialogLatch` 会按窗口宽度算一个定值传进来。
   */
  @Param cardWidth: number = 0;
  @Event onAction: () => void = (): void => {};
  @Event onDismiss: () => void = (): void => {};

  private hasAction(): boolean { return this.actionLabel.length > 0; }

  build() {
    Row({ space: this.inline ? Space.s8 : Space.s12 }) {
      Stack() {
        Glyph({ glyph: this.hasAction() ? 'checkCircle' : 'alert', glyphSize: 20,
          glyphTone: this.hasAction() ? Palette.brand : Palette.warning, glyphWeight: 1.8 })
      }
      .width(28)
      .height(28)
      .borderRadius(Radius.full)
      .backgroundColor(this.hasAction() ? Palette.brandFaint : Palette.chipWarnBg)

      Text(this.text)
        .fontSize(Font.aux)
        .lineHeight(Font.auxLine)
        .fontColor(this.inline ? Palette.fontPrimary : TransparentGlass.foreground())
        .layoutWeight(1)
        .maxLines(this.inline ? undefined : 2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      if (this.hasAction()) {
        Text(this.actionLabel)
          .fontSize(Font.aux)
          .fontWeight(FontWeight.Medium)
          .fontColor(Palette.brand)
          .maxLines(1)
          .constraintSize({ minWidth: Control.buttonSmall, minHeight: Control.buttonSmall })
          .textAlign(TextAlign.Center)
          .padding({ left: Space.s8, right: Space.s8 })
          .borderRadius(Radius.r6)
          .accessibilityText(this.actionLabel)
          .onClick((): void => { this.onAction(); })
      }
      IconButton({ glyph: 'close', glyphSize: 16, diameter: 32, plain: true,
        tone: this.inline ? Palette.fontPrimary : TransparentGlass.foreground(), accessibilityLabel: '关闭提示', onAction: this.onDismiss })
    }
    .width(this.cardWidth > 0 ? this.cardWidth : '100%')
    .constraintSize({ minHeight: Control.row, maxWidth: this.inline ? Control.noticeMax : undefined })
    .backgroundColor(this.inline ? Palette.card : Color.Transparent)
    .borderRadius(this.inline ? Radius.r12 : 0)
    .padding({ left: Space.s12, right: Space.s8, top: Space.s8, bottom: Space.s8 })
  }
}

/** One consistent selection state in grids and full-screen discovery preview. */
@ComponentV2
export struct PictureSelectionButton {
  @Param selected: boolean = false;
  @Param diameter: number = Control.pictureSelection;
  @Param unselectedTone: ResourceColor = Palette.fontPrimary;
  @Event onAction: () => void = (): void => {};

  build() {
    Button({ type: ButtonType.Circle }) {
      Glyph({ glyph: this.selected ? 'checkCircle' : 'circle', glyphSize: this.diameter * 0.58,
        glyphTone: this.selected ? Palette.brand : this.unselectedTone, glyphWeight: 2 })
    }
    .width(this.diameter).height(this.diameter)
    .backgroundColor(Color.Transparent)
    .accessibilityText(this.selected ? '已选中，取消选择此图' : '未选中，选择此图')
    .accessibilitySelected(this.selected)
    .onClick((): void => { this.onAction(); })
  }
}

/** Status pill: a pulsing dot while the task is in flight, a glyph when settled. */
@ComponentV2
export struct StatusChip {
  @Param status: string = 'queued';

  private label(): string {
    if (this.status === 'queued') {
      return '排队中';
    }
    if (this.status === 'starting') {
      return '正在启动';
    }
    if (this.status === 'waiting') {
      return '等待中';
    }
    if (this.status === 'running' || this.status === 'downloading') {
      return '下载中';
    }
    if (this.status === 'paused') {
      return '已暂停';
    }
    if (this.status === 'packing') {
      return '打包中';
    }
    if (this.status === 'completed') {
      return '已完成';
    }
    if (this.status === 'failed') {
      return '失败';
    }
    if (this.status === 'cancelled') {
      return '已取消';
    }
    return this.status;
  }

  private pulsing(): boolean {
    return this.status === 'running' || this.status === 'downloading' || this.status === 'packing';
  }

  private tone(): Resource {
    if (this.pulsing()) {
      return Palette.brand;
    }
    if (this.status === 'completed') {
      return Palette.confirm;
    }
    if (this.status === 'failed') {
      return Palette.warning;
    }
    return Palette.fontSecondary;
  }

  private chipFill(): Resource {
    if (this.pulsing()) {
      return Palette.brandFaint;
    }
    if (this.status === 'completed') {
      return Palette.chipOkBg;
    }
    if (this.status === 'failed') {
      return Palette.chipWarnBg;
    }
    return Palette.cardSunken;
  }

  private glyph(): string {
    if (this.status === 'completed') {
      return 'checkCircle';
    }
    if (this.status === 'failed') {
      return 'alert';
    }
    if (this.status === 'cancelled') {
      return 'xCircle';
    }
    if (this.status === 'paused') {
      return 'pause';
    }
    return 'clock';
  }

  build() {
    Row({ space: Space.s4 }) {
      if (this.pulsing()) {
        Circle().width(6).height(6).fill(this.tone())
      } else {
        Glyph({ glyph: this.glyph(), glyphSize: 12, glyphTone: this.tone(), glyphWeight: 2.2 })
      }
      Text(this.label())
        .fontSize(Font.chip)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.tone())
    }
    .constraintSize({ minHeight: Control.chip })
    .padding({ left: Space.s6, right: Space.s6 })
    .borderRadius(Radius.r4)
    .backgroundColor(this.chipFill())
  }
}

/** Thin progress track. */
@ComponentV2
export struct ProgressBar {
  @Param value: number = 0;
  /** 'brand' | 'ok' | 'warn' */
  tone: string = 'brand';
  /** Sweeping fill used while packing. */
  @Param striped: boolean = false;

  private fill(): Resource {
    if (this.tone === 'ok') {
      return Palette.confirm;
    }
    if (this.tone === 'warn') {
      return Palette.warning;
    }
    return Palette.brand;
  }

  /** Diagonal stripes overlay, used while a batch is being packed. */
  private stripes(): LinearGradientOptions {
    if (!this.striped) {
      return { angle: 0, colors: [[Color.Transparent, 0], [Color.Transparent, 1]] };
    }
    return {
      angle: 115,
      repeating: true,
      colors: [[Palette.progressStripe, 0], [Palette.progressStripe, 0.25], [Color.Transparent, 0.25], [Color.Transparent, 0.5]]
    };
  }

  build() {
    Stack({ alignContent: Alignment.Start }) {
      Row()
        .width('100%')
        .height(4)
        .borderRadius(Radius.full)
        .backgroundColor(Palette.cardSunken)
      Row()
        .width(Math.max(2, Math.min(100, this.value)).toString() + '%')
        .height(4)
        .borderRadius(Radius.full)
        .backgroundColor(this.fill())
        .linearGradient(this.stripes())
        .animation({ duration: uiMotion.duration(Motion.normal), curve: Curve.EaseOut })
    }
    .width('100%')
    .height(4)
  }
}

/** Pill button: primary / tonal / ghost / danger. */
@ComponentV2
export struct PillButton {
  @Param label: string = '';
  /** 'primary' | 'tonal' | 'ghost' | 'danger' | 'flat' */
  @Param variant: string = 'ghost';
  /** @Prop so a caller may flip the icon at runtime (e.g. single / ZIP mode). */
  @Param icon: string = '';
  @Param small: boolean = false;
  /** Stretch to the full width of its parent. */
  @Param block: boolean = false;
  /**
   * Whether the button responds; an inactive primary greys out.
   * @Prop (not a plain member) so a caller's state change re-renders the button.
   */
  @Param active: boolean = true;
  @Event onAction: () => void = () => {
  };

  private surfaceColor(): ResourceColor {
    // 'flat'：透明底，用于承载在共享玻璃背板上的文字按钮。
    if (this.variant === 'flat') {
      return Color.Transparent;
    }
    if (!this.active) {
      return Palette.cardSunken;
    }
    if (this.variant === 'primary') {
      return Palette.primaryButton;
    }
    if (this.variant === 'tonal') {
      return Palette.brandFaint;
    }
    if (this.variant === 'danger') {
      return Palette.dangerBg;
    }
    return Palette.cardSunken;
  }

  private labelColor(): ResourceColor {
    if (!this.active) {
      return Palette.fontTertiary;
    }
    if (this.variant === 'primary') {
      return Palette.fontOnPrimary;
    }
    if (this.variant === 'tonal') {
      return Palette.brand;
    }
    if (this.variant === 'danger') {
      return Palette.warning;
    }
    return Palette.fontPrimary;
  }

  /** No label + an icon: the caller wants a round icon button, not an oval pill. */
  private iconOnly(): boolean {
    return this.label.length === 0 && this.icon.length > 0;
  }

  private buttonHeight(): number {
    return ResponsiveLayout.buttonHeight(this.small, SCREEN_INSETS.fontScale);
  }

  private padSide(): number {
    if (this.iconOnly()) {
      return 0;
    }
    return this.small ? Space.s12 : Space.s18;
  }

  build() {
    Button({ type: ButtonType.Normal }) {
      Row({ space: this.small ? Space.s2 : Space.s6 }) {
        if (this.icon.length > 0) {
          Glyph({
            glyph: this.icon,
            glyphSize: this.small ? 15 : 17,
            glyphTone: this.labelColor(),
            glyphWeight: 1.9
          })
        }
        if (this.label.length > 0) {
        Text(this.label)
          .fontSize(this.small ? Font.buttonSmall : Font.button)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.labelColor())
          .lineHeight(this.small ? Font.buttonSmallLine : Font.buttonLine)
          .maxLines(2)
          .textAlign(TextAlign.Center)
        }
      }
      .justifyContent(FlexAlign.Center)
    }
    .width(this.block ? '100%' : (this.iconOnly() ? this.buttonHeight() : undefined))
    .constraintSize({ minHeight: this.buttonHeight() })
    .padding({ left: this.padSide(), right: this.padSide(), top: this.small ? Space.s4 : Space.s6, bottom: this.small ? Space.s4 : Space.s6 })
    .backgroundColor(this.surfaceColor())
    .borderRadius(Radius.full)
    .enabled(this.active)
    .accessibilityText(this.label.length > 0 ? this.label : this.icon)
    .stateEffect(this.active)
    .onClick(() => {
      if (this.active) {
        this.onAction();
      }
    })
  }
}

/** Card surface. */
@ComponentV2
export struct Card {
  @Param pad: number = Space.s12;
  @BuilderParam content: () => void = this.slot;

  @Builder
  private slot(): void {
  }

  build() {
    Column() {
      this.content()
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(this.pad)
    .borderRadius(Radius.r12)
    .backgroundColor(Palette.card)
    .shadow(Shadow.card())
  }
}

/** Section heading with up to three trailing text actions. */
@ComponentV2
export struct SectionHead {
  @Param heading: string = '';
  /** @Prop: callers pass live counters ("已选 3" / occupancy) into this slot. */
  @Param meta: string = '';
  @Param actionLabel: string = '';
  @Param secondLabel: string = '';
  @Param thirdLabel: string = '';
  /**
   * @Prop：智感握姿开启且系统识别到握持左手时，把三个文字操作移到左侧，
   * 让它们落在拇指够得着的一侧。
   */
  @Param mirror: boolean = false;
  @Event onAction: () => void = () => {
  };
  @Event onSecond: () => void = () => {
  };
  @Event onThird: () => void = () => {
  };

  /** 标题与计数；计数永远跟在标题后面，镜像时整块靠右。 */
  @Builder
  private title() {
    Text(this.heading)
      .fontSize(Font.sectionTitle)
      .lineHeight(Font.sectionLine)
      .margin({ right: Space.s4 })
      .fontWeight(FontWeight.Medium)
      .fontColor(Palette.fontPrimary)
    if (this.meta.length > 0) {
      Text(this.meta)
        .fontSize(Font.sectionMeta)
        .lineHeight(Font.captionLine)
        .fontColor(Palette.fontTertiary)
    }
  }

  /** 最多三个文字操作，顺序固定：「全选 / 反选 / 清空」不因镜像而调换。 */
  @Builder
  private actions() {
    if (this.actionLabel.length > 0) {
      Text(this.actionLabel)
        .fontSize(Font.aux)
        .lineHeight(Font.auxLine)
        .fontWeight(FontWeight.Medium)
        .fontColor(Palette.brand)
        .constraintSize({ minWidth: Control.buttonSmall, minHeight: Control.buttonSmall })
        .textAlign(TextAlign.Center)
        .padding({ left: Space.s4, right: Space.s4 })
        .borderRadius(Radius.r4)
        .onClick(() => {
          this.onAction();
        })
    }
    if (this.secondLabel.length > 0) {
      Text(this.secondLabel)
        .fontSize(Font.aux)
        .lineHeight(Font.auxLine)
        .fontWeight(FontWeight.Medium)
        .fontColor(Palette.brand)
        .constraintSize({ minWidth: Control.buttonSmall, minHeight: Control.buttonSmall })
        .textAlign(TextAlign.Center)
        .padding({ left: Space.s4, right: Space.s4 })
        .borderRadius(Radius.r4)
        .onClick(() => {
          this.onSecond();
        })
    }
    if (this.thirdLabel.length > 0) {
      Text(this.thirdLabel)
        .fontSize(Font.aux)
        .lineHeight(Font.auxLine)
        .fontWeight(FontWeight.Medium)
        .fontColor(Palette.brand)
        .constraintSize({ minWidth: Control.buttonSmall, minHeight: Control.buttonSmall })
        .textAlign(TextAlign.Center)
        .padding({ left: Space.s4, right: Space.s4 })
        .borderRadius(Radius.r4)
        .onClick(() => {
          this.onThird();
        })
    }
  }

  build() {
    Flex({ wrap: FlexWrap.Wrap, direction: this.mirror ? FlexDirection.RowReverse : FlexDirection.Row,
      justifyContent: FlexAlign.SpaceBetween, alignItems: ItemAlign.Center }) {
      if (this.heading.length > 0 || this.meta.length > 0) {
        Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
          this.title()
        }.constraintSize({ maxWidth: '100%' })
      }
      Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
        this.actions()
      }.constraintSize({ maxWidth: '100%' })
    }
    .width('100%')
    .padding({ left: Space.s2, right: Space.s2 })
  }
}

/** Centred empty state. */
@ComponentV2
export struct EmptyState {
  @Param glyph: string = 'inbox';
  /** @Prop: the gallery swaps this between "图库还是空的" and "没有匹配的图片". */
  @Param heading: string = '';
  @Param body: string = '';

  build() {
    Column({ space: Space.s12 }) {
      Stack() {
        Glyph({ glyph: this.glyph, glyphSize: 40, glyphTone: Palette.fontSecondary, glyphWeight: 1.7 })
      }
      .width(56)
      .height(56)
      .borderRadius(Radius.full)
      .backgroundColor(Palette.cardSunken)

      Text(this.heading)
        .fontSize(Font.sectionTitle)
        .lineHeight(Font.sectionLine)
        .fontWeight(FontWeight.Medium)
        .fontColor(Palette.fontSecondary)
      if (this.body.length > 0) {
        Text(this.body)
          .fontSize(Font.aux)
          .lineHeight(Font.subtitleLine)
          .fontColor(Palette.fontTertiary)
          .maxLines(3)
          .textAlign(TextAlign.Center)
          .constraintSize({ maxWidth: 240 })
      }
    }
    .width('100%')
    .padding({ left: Space.s16, right: Space.s16, top: Space.s24, bottom: Space.s24 })
    .justifyContent(FlexAlign.Center)
  }
}

/** Inline hint row with a leading glyph. */
@ComponentV2
export struct HintRow {
  @Param glyph: string = 'sparkle';
  @Param text: string = '';

  build() {
    Row({ space: Space.s4 }) {
      // Glyph and text are both top-aligned, so this nudge is what lines the
      // icon up with the text. The prototype asks for 2px (`.hintrow svg
      // { margin-top: 2px }`), which centres the icon on the 18vp line box; CJK
      // ink sits ~1vp below that box centre, so 3 is what actually looks level
      // (measured on device: 3px/1vp off at 2, aligned at 3).
      Glyph({ glyph: this.glyph, glyphSize: 14, glyphTone: Palette.fontTertiary, glyphWeight: 1.8 })
        .margin({ top: 3 })
      Text(this.text)
        .fontSize(Font.caption)
        .lineHeight(Font.auxLine)
        .fontColor(Palette.fontTertiary)
        .layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
    .padding({ left: Space.s2, right: Space.s2 })
  }
}

/**
 * One settings row: leading glyph, title, description, trailing control.
 *
 * 图标底色与字色**固定**是品牌色（`brandFaint` + `brand`），没有开关：设置页每一行的图标
 * 必须长成同一副样子。原来只有「沉浸光感 / 智感握姿 / 防窥保护」三行是品牌色，其余是灰底
 * 灰字，同一个卡片里两种观感；现在统一按沉浸光感那一版处理，见 README「图标」。
 */
@ComponentV2
export struct ListRow {
  /** @Prop: 主题行会随深浅色在 sun / moon 之间切。 */
  @Param glyph: string = 'dot';
  @Param heading: string = '';
  /** @Prop: 少数行的描述会跟着状态变（如防窥保护、下载位置）。 */
  @Param aux: string = '';
  @BuilderParam trailing: () => void = this.slot;
  @Event onAction: () => void = () => {
  };

  @Builder
  private slot(): void {
  }

  build() {
    if (ResponsiveLayout.stackedDetails(ScreenMetrics.width(), SCREEN_INSETS.fontScale)) {
      Column() {
        StackedRow({ glyph: this.glyph, heading: this.heading, aux: this.aux }) {
          this.trailing()
        }
      }
      .width('100%')
      .onClick((): void => { this.onAction(); })
    } else {
    Row({ space: Space.s8 }) {
      Stack() {
        Glyph({
          glyph: this.glyph,
          glyphSize: 20,
          glyphTone: Palette.brand,
          glyphWeight: 1.7
        })
      }
      .width(28)
      .height(28)
      .borderRadius(Radius.r6)
      .backgroundColor(Palette.brandFaint)

      Column({ space: Space.s2 }) {
        Text(this.heading)
          .fontSize(Font.body)
          .lineHeight(Font.bodyLine)
          .fontWeight(FontWeight.Medium)
          .fontColor(Palette.fontPrimary)
        if (this.aux.length > 0) {
          Text(this.aux)
            .fontSize(Font.aux)
            .lineHeight(Font.auxLine)
            .fontColor(Palette.fontSecondary)

        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      this.trailing()
    }
    .width('100%')
    .constraintSize({ minHeight: this.aux.length > 0 ? Control.rowDouble : Control.row })
    .padding({ left: Space.s12, right: Space.s12,
      top: this.aux.length > 0 ? Space.s8 : 0, bottom: this.aux.length > 0 ? Space.s8 : 0 })
    .onClick(() => {
      this.onAction();
    })
    }
  }
}

/** A settings row: leading glyph, title, description, then a control below. */
@ComponentV2
export struct StackedRow {
  /** @Prop：入参会在运行时变时必须这样声明，V1 不会把新值刷进普通成员。 */
  @Param glyph: string = 'dot';
  @Param heading: string = '';
  /** @Prop: the subtitle describes the current value. */
  @Param aux: string = '';
  @BuilderParam control: () => void = this.slot;

  @Builder
  private slot(): void {
  }

  build() {
    Row({ space: Space.s8 }) {
      // 图标底色与字色和 ListRow 完全一致：设置页所有行的图标只有这一种观感。
      Stack() {
        Glyph({ glyph: this.glyph, glyphSize: 20, glyphTone: Palette.brand, glyphWeight: 1.7 })
      }
      .width(28)
      .height(28)
      .borderRadius(Radius.r6)
      .backgroundColor(Palette.brandFaint)

      Column({ space: Space.s2 }) {
        Text(this.heading)
          .fontSize(Font.body)
          .lineHeight(Font.bodyLine)
          .fontWeight(FontWeight.Medium)
          .fontColor(Palette.fontPrimary)
        if (this.aux.length > 0) {
          Text(this.aux)
            .fontSize(Font.aux)
            .lineHeight(Font.auxLine)
            .fontColor(Palette.fontSecondary)
        }
        Column() {
          this.control()
        }
        .margin({ top: Space.s8 })
        .alignItems(HorizontalAlign.Start)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
    .constraintSize({ minHeight: this.aux.length > 0 ? Control.rowDouble : Control.row })
    .padding({ left: Space.s12, right: Space.s12,
      top: this.aux.length > 0 ? Space.s8 : 0, bottom: this.aux.length > 0 ? Space.s8 : 0 })
  }
}

/** 重命名表单内容，由页面的系统 bindSheet 承载。 */
@ComponentV2
export struct RenameDialog {
  @Param heading: string = '';
  @Param initial: string = '';
  @Event onSave: (name: string) => void = () => {
  };
  @Event onClose: () => void = () => {
  };

  @Local private draft: string = '';
  private controller: TextInputController | undefined = this.createController();

  private createController(): TextInputController | undefined {
    if (canIUse('SystemCapability.ArkUI.ArkUI.Full')) {
      // @SuppressWarnings syscap
      return new TextInputController();
    }
    return undefined;
  }
  private selectOnFocus: boolean = true;
  private readonly inputId: string = 'rename-dialog-input';

  aboutToAppear(): void {
    this.draft = this.initial;
    this.selectOnFocus = true;
  }

  /** 默认保留最后一个扩展名；隐藏文件、无扩展名和点结尾名称按全名处理。 */
  private selectionEnd(): number {
    const dot: number = this.draft.lastIndexOf('.');
    return dot > 0 && dot < this.draft.length - 1 ? dot : this.draft.length;
  }

  private submit(): void {
    const next: string = this.draft.trim();
    if (next.length > 0) {
      this.onSave(next);
    }
  }

  build() {
    Column({ space: Space.s12 }) {
      Text(this.heading)
        .fontSize(Font.hero).lineHeight(Font.heroLine).fontWeight(FontWeight.Medium)
        .fontColor(TransparentGlass.foreground()).width('100%')
      TextInput({ text: this.draft, controller: this.controller })
        .id(this.inputId)
        .fontSize(Font.body).fontColor(Palette.fontPrimary).caretColor(Palette.brand)
        .backgroundColor(Palette.cardSunken).borderRadius(Radius.r12)
        .constraintSize({ minHeight: Control.field })
        .padding({ left: Space.s16, right: Space.s16 })
        .enableKeyboardOnFocus(true)
        .onAppear((): void => { focusControl.requestFocus(this.inputId); })
        .onFocus((): void => {
          if (!this.selectOnFocus) { return; }
          this.selectOnFocus = false;
          this.controller?.setTextSelection(0, this.selectionEnd());
        })
        .onChange((value: string): void => { this.draft = value; })
      Row({ space: Space.s8 }) {
        Column() {
          PillButton({ label: '取消', variant: 'ghost', block: true, onAction: this.onClose })
        }.layoutWeight(1)
        Column() {
          PillButton({ label: '保存', variant: 'primary', block: true,
            active: this.draft.trim().length > 0, onAction: (): void => { this.submit(); } })
        }.layoutWeight(1)
      }.width('100%').margin({ top: Space.s4 })
    }
    .width('100%')
    .padding(Space.s16)
  }
}
