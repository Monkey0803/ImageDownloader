import { LengthMetrics } from '@kit.ArkUI';
import { BlurStrategy, hdsMaterial, HdsTabsFloatingStyle, HdsTitleBarContentStyle,
  HdsNavigationTitleBarStyle, ScrollEffectType, SystemMaterialParams, TitleBarStyleOptions } from '@kit.UIDesignKit';
import { HdsShellPlan, hdsShellPlan } from '../../util/HdsShellPolicy';
import { SettingsViewModel } from '../../viewmodel/SettingsViewModel';
import { MaterialController } from '../../service/MaterialController';
import { Palette } from '../../theme/Tokens';

/**
 * HDS 壳层样式：把「材质能力 → 标题栏 / 页签栏外观」的配方收在一处。
 *
 * Index 与各个目的地只传当前状态，不再各自拼 `thermoCtrl`、模糊策略、滚动阈值；
 * 设备能力判断仍走 `MaterialController.hdsParams`，保持改造前唯一入口。
 */
export function shellPlanFor(settings: SettingsViewModel, tab: number, browserOpen: boolean,
  safeBottom: number): HdsShellPlan {
  const supported: boolean = MaterialController.hdsParams(settings.materialType, settings.materialLevel,
    settings.lightEffect).materialType !== hdsMaterial.MaterialType.NONE;
  return hdsShellPlan(tab, browserOpen, settings.lightEffect, settings.materialType, supported, safeBottom);
}

export function shellTabsStyle(plan: HdsShellPlan, settings: SettingsViewModel, gripEnabled: boolean,
  barWidth: number, sideMargin: number): HdsTabsFloatingStyle {
  const style: HdsTabsFloatingStyle = {
    barWidth: { smallWidth: barWidth, mediumWidth: barWidth, largeWidth: barWidth },
    barBottomMargin: plan.bottomMargin, thermoCtrl: plan.tabMaterial,
    barSideMargin: sideMargin,
    adaptToHandedness: gripEnabled
  };
  style.systemMaterialEffect = MaterialController.hdsParams(settings.materialType, settings.materialLevel,
    plan.tabMaterial);
  style.gradientMask = { maskColor: Color.Transparent };
  return style;
}

/** 根页与子页面共用 HDS 标题材质；静止透明，滚动后才出现玻璃背板。 */
export function shellTitleStyle(plan: HdsShellPlan, settings: SettingsViewModel, peeking: boolean,
  scrollEffect: boolean = true, scrollStart: number = 0): TitleBarStyleOptions {
  const content: HdsTitleBarContentStyle = {
    titleStyle: { mainTitleColor: Palette.fontPrimary, subTitleColor: Palette.fontSecondary },
    menuStyle: { textColor: Palette.fontPrimary, iconColor: Palette.fontPrimary },
    backIconStyle: { iconColor: Palette.fontPrimary, backgroundColor: Palette.card },
    dividerStyle: { dividerColor: Palette.divider }
  };
  const wantsGlass: boolean = plan.wantsTitleGlass && !peeking;
  // 系统材质受设备能力限制；模拟器上通常为 NONE，此时靠原生模糊补滚动玻璃观感。
  const material: SystemMaterialParams = MaterialController.hdsParams(settings.materialType,
    settings.materialLevel, wantsGlass);
  const materialActive: boolean = wantsGlass && material.materialType !== hdsMaterial.MaterialType.NONE;
  // 静止态保持透明；滚动后材质开启时用半透明玻璃，关闭 / 无材质 / 防窥回退语义实色。
  const scrolledSurface: ResourceColor = wantsGlass ? Palette.titleGlass : Palette.bg;
  const original: HdsNavigationTitleBarStyle = {
    contentStyle: content, backgroundStyle: { backgroundColor: Color.Transparent, maskExtraHeight: 0 }
  };
  const scrolled: HdsNavigationTitleBarStyle = {
    contentStyle: content, backgroundStyle: { backgroundColor: scrolledSurface, maskExtraHeight: 0 }
  };
  const style: TitleBarStyleOptions = scrollEffect
    ? {
      originalStyle: original, scrollEffectStyle: scrolled, thermoCtrl: materialActive,
      blurStrategy: wantsGlass ? BlurStrategy.ADAPTIVE : BlurStrategy.DISABLE,
      systemMaterialEffect: material,
      scrollEffectOpts: {
        enableScrollEffect: true,
        scrollEffectType: materialActive ? ScrollEffectType.IMMERSIVE_GRADIENT_BLUR
          : ScrollEffectType.COMMON_BLUR,
        blurEffectiveStartOffset: LengthMetrics.vp(scrollStart),
        blurEffectiveEndOffset: LengthMetrics.vp(scrollStart + 20)
      }
    }
    : {
      // 没有绑定滚动容器时不要开热控与渐变模糊遮罩：MaskBlur 会越过标题栏下边界
      // 往内容区多铺一段（实测约 32vp），压在地址栏下方第一个内容上。
      originalStyle: scrolled, scrollEffectStyle: scrolled, thermoCtrl: false,
      blurStrategy: wantsGlass ? BlurStrategy.ADAPTIVE : BlurStrategy.DISABLE,
      systemMaterialEffect: material
    };
  return style;
}

/** 任务控件浮在 HDS 标题之上；只有设备不支持系统材质时用原生模糊补滚动玻璃观感。 */
export function shellTitleFallbackBlur(plan: HdsShellPlan, peeking: boolean): BlurStyle {
  if (peeking || !plan.wantsTitleGlass || plan.titleMaterial) {
    return BlurStyle.NONE;
  }
  return BlurStyle.COMPONENT_THIN;
}
