import { Space } from '../theme/UiValues';
import { TAB_DISCOVER } from '../model/Navigation';

export interface HdsShellPlan {
  showTabs: boolean;
  /** 用户开启沉浸光感且未选择「无材质效果」；与设备能力无关。 */
  wantsTitleGlass: boolean;
  /** HDS 系统沉浸材质在当前设备上真正可用。 */
  titleMaterial: boolean;
  tabMaterial: boolean;
  bottomMargin: number;
}

/** Keep navigation, material and safe-area decisions in one testable place. */
export function hdsShellPlan(tab: number, browserOpen: boolean, lightEffect: boolean,
  materialType: string, immersiveSupported: boolean, indicatorHeight: number): HdsShellPlan {
  const showTabs: boolean = tab !== TAB_DISCOVER || browserOpen;
  const wantsTitleGlass: boolean = lightEffect && materialType !== 'none';
  const titleMaterial: boolean = wantsTitleGlass && immersiveSupported;
  const tabMaterial: boolean = titleMaterial && showTabs;
  const safeHeight: number = Number.isFinite(indicatorHeight) ? Math.max(0, indicatorHeight) : 0;
  return { showTabs: showTabs, wantsTitleGlass: wantsTitleGlass, titleMaterial: titleMaterial,
    tabMaterial: tabMaterial, bottomMargin: showTabs ? safeHeight + Space.s8 : 0 };
}
