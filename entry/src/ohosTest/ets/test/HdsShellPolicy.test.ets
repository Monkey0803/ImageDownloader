import { describe, it, expect } from '@ohos/hypium';
import { hdsShellPlan, HdsShellPlan } from '../../../main/ets/util/HdsShellPolicy';
import { TAB_DISCOVER, TAB_LIBRARY } from '../../../main/ets/model/Navigation';

export default function hdsShellPolicyTest() {
  describe('HdsShellPolicy', () => {
    it('uses_the_same_tab_material_on_web_and_hides_tabs_on_results', 0, () => {
      const browser: HdsShellPlan = hdsShellPlan(TAB_DISCOVER, true, true, 'adaptive', true, 35);
      expect(browser.showTabs).assertTrue();
      expect(browser.wantsTitleGlass).assertTrue();
      expect(browser.tabMaterial).assertTrue();
      expect(browser.titleMaterial).assertTrue();
      // Floating navigation sits 8vp above the actual system safe area.
      expect(browser.bottomMargin).assertEqual(43);
      expect(hdsShellPlan(TAB_LIBRARY, true, true, 'adaptive', true, 0).bottomMargin).assertEqual(8);
      expect(hdsShellPlan(TAB_LIBRARY, true, true, 'adaptive', true, -5).bottomMargin).assertEqual(8);
      expect(hdsShellPlan(TAB_LIBRARY, true, true, 'adaptive', true, Number.NaN).bottomMargin).assertEqual(8);
      const results: HdsShellPlan = hdsShellPlan(TAB_DISCOVER, false, true, 'adaptive', true, 0);
      expect(results.showTabs).assertFalse();
      expect(results.tabMaterial).assertFalse();
      expect(results.bottomMargin).assertEqual(0);
    });

    it('enables_both_hds_slots_and_respects_disabled_or_unsupported_material', 0, () => {
      expect(hdsShellPlan(TAB_LIBRARY, true, true, 'immersive', true, 12).tabMaterial).assertTrue();
      expect(hdsShellPlan(TAB_LIBRARY, true, false, 'immersive', true, 12).titleMaterial).assertFalse();
      expect(hdsShellPlan(TAB_LIBRARY, true, true, 'none', true, 12).tabMaterial).assertFalse();
      expect(hdsShellPlan(TAB_LIBRARY, true, true, 'adaptive', false, 12).tabMaterial).assertFalse();
    });

    it('keeps_the_user_glass_request_when_the_device_has_no_system_material', 0, () => {
      const unsupported: HdsShellPlan = hdsShellPlan(TAB_LIBRARY, true, true, 'adaptive', false, 12);
      expect(unsupported.wantsTitleGlass).assertTrue();
      expect(unsupported.titleMaterial).assertFalse();
      expect(unsupported.tabMaterial).assertFalse();

      expect(hdsShellPlan(TAB_LIBRARY, true, false, 'adaptive', true, 12).wantsTitleGlass).assertFalse();
      expect(hdsShellPlan(TAB_LIBRARY, true, true, 'none', true, 12).wantsTitleGlass).assertFalse();
    });
  });
}
