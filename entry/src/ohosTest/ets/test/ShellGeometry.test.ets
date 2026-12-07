import { describe, expect, it } from '@ohos/hypium';
import {
  shellBrowserSheetHeight,
  shellLibraryStickyExtra,
  shellMetrics,
  shellNoticeHidden,
  shellNoticeInline,
  shellNoticeTopInset,
  shellRootHeaderHeight,
  shellRootScrollStart,
  shellToTopBottomInset,
  shellToTopSideInset,
  shellTopVisible,
  ShellMetrics
} from '../../../main/ets/util/ShellGeometry';
import { HdsShellPlan } from '../../../main/ets/util/HdsShellPolicy';
import { TAB_DISCOVER, TAB_LIBRARY, TAB_SETTINGS, TAB_TASKS } from '../../../main/ets/model/Navigation';

function metrics(): ShellMetrics {
  return {
    hdsMainTitleHeight: 56,
    addressBarHeight: 40,
    titlePad: 8,
    libraryHeaderHeight: 44,
    libraryStickyHeight: 18,
    tasksFilterHeight: 32,
    rootTitleHeight: 56,
    tbGap: 8,
    navHeight: 56,
    windowHeight: 800,
    // 内容页边距快照 = max(ScreenMetrics.sideInset(safeLeft), sideInset(safeRight))，
    // 当前 safeRight = 24 时为 24 + 8 = 32。
    sideInset: 32,
    safeTop: 28,
    safeBottom: 20,
    safeLeft: 0,
    safeRight: 24
  };
}

function plan(bottomMargin: number): HdsShellPlan {
  return {
    showTabs: bottomMargin > 0,
    wantsTitleGlass: true,
    titleMaterial: true,
    tabMaterial: bottomMargin > 0,
    bottomMargin: bottomMargin
  };
}

export default function shellGeometryTest() {
  describe('ShellGeometry', () => {
    it('computes_library_sticky_extra_only_when_group_visible', 0, () => {
      const m: ShellMetrics = metrics();
      expect(shellLibraryStickyExtra(m, 0, false)).assertEqual(0);
      expect(shellLibraryStickyExtra(m, 2, true)).assertEqual(0);
      expect(shellLibraryStickyExtra(m, 2, false)).assertEqual(8 + m.libraryStickyHeight);
    });

    it('computes_root_header_height_for_every_tab', 0, () => {
      const m: ShellMetrics = metrics();
      expect(shellRootHeaderHeight(m, TAB_DISCOVER, 0)).assertEqual(40 + 8 * 2);
      expect(shellRootHeaderHeight(m, TAB_TASKS, 0)).assertEqual(56 + 8 + 32);
      expect(shellRootHeaderHeight(m, TAB_LIBRARY, 26)).assertEqual(56 + 44 + 8 + 26);
      expect(shellRootHeaderHeight(m, TAB_SETTINGS, 26)).assertEqual(56);
    });

    it('keeps_negative_scroll_start_for_list_and_waterflow', 0, () => {
      const m: ShellMetrics = metrics();
      expect(shellRootScrollStart(m, TAB_TASKS)).assertEqual(-(28 + 56 + 8 + 32 + 8));
      expect(shellRootScrollStart(m, TAB_LIBRARY)).assertEqual(-(28 + 56 + 8 + 44 + 8));
      expect(shellRootScrollStart(m, TAB_SETTINGS)).assertEqual(0);
      expect(shellRootScrollStart(m, TAB_DISCOVER)).assertEqual(0);
    });

    it('places_notice_below_each_tab_header', 0, () => {
      const m: ShellMetrics = metrics();
      expect(shellNoticeTopInset(m, TAB_LIBRARY, 26)).assertEqual(28 + 56 + 8 + 44 + 8 + 26 + 8);
      expect(shellNoticeTopInset(m, TAB_DISCOVER, 0)).assertEqual(28 + 40 + 8 * 2 + 8 + 8);
      expect(shellNoticeTopInset(m, TAB_SETTINGS, 0)).assertEqual(28 + 56 + 8);
      expect(shellNoticeTopInset(m, TAB_TASKS, 0)).assertEqual(28 + 56 + 8 + 32 + 8 + 8);
    });

    it('anchors_to_top_button_above_or_below_floating_tabs', 0, () => {
      const m: ShellMetrics = metrics();
      expect(shellToTopBottomInset(m, plan(43))).assertEqual(43 + 56 + 16);
      expect(shellToTopBottomInset(m, plan(0))).assertEqual(56 + 16);
    });

    it('uses_content_side_inset_for_top_button', 0, () => {
      const m: ShellMetrics = metrics();
      // 任务页与图库页共用同一颗按钮，也共用这份内容页边距。
      expect(shellToTopSideInset(m)).assertEqual(32);
      const wide: ShellMetrics = metrics();
      wide.sideInset = 16;
      expect(shellToTopSideInset(wide)).assertEqual(16);
    });

    it('caps_browser_sheet_height_and_keeps_minimum', 0, () => {
      const m: ShellMetrics = metrics();
      expect(shellBrowserSheetHeight(m, 0)).assertEqual(200);
      expect(shellBrowserSheetHeight(m, 1)).assertEqual(150 + 64 + 20);
      expect(shellBrowserSheetHeight(m, 10)).assertEqual(480);
      const short: ShellMetrics = metrics();
      short.windowHeight = 300;
      expect(shellBrowserSheetHeight(short, 0)).assertEqual(180);
    });

    it('hides_notice_for_hidden_peeking_or_locked_states', 0, () => {
      expect(shellNoticeHidden(true, false, true, false)).assertFalse();
      expect(shellNoticeHidden(false, false, true, false)).assertTrue();
      expect(shellNoticeHidden(true, true, true, false)).assertTrue();
      expect(shellNoticeHidden(true, false, false, false)).assertTrue();
      expect(shellNoticeHidden(true, false, true, true)).assertTrue();
    });

    it('inlines_notice_only_on_tasks_or_discover_results', 0, () => {
      expect(shellNoticeInline(TAB_TASKS, true, 'library', '已保存')).assertTrue();
      expect(shellNoticeInline(TAB_DISCOVER, false, 'library', '已保存')).assertTrue();
      expect(shellNoticeInline(TAB_DISCOVER, true, 'library', '已保存')).assertFalse();
      expect(shellNoticeInline(TAB_TASKS, true, '', '已保存')).assertFalse();
      expect(shellNoticeInline(TAB_TASKS, true, 'library', '')).assertFalse();
      expect(shellNoticeInline(TAB_LIBRARY, true, 'library', '已保存')).assertFalse();
    });

    it('shows_top_button_for_the_scrolled_active_tab_only', 0, () => {
      expect(shellTopVisible(TAB_TASKS, true, true, false, false)).assertTrue();
      expect(shellTopVisible(TAB_TASKS, true, false, true, true)).assertFalse();
      expect(shellTopVisible(TAB_LIBRARY, true, false, true, false)).assertTrue();
      expect(shellTopVisible(TAB_DISCOVER, false, false, false, true)).assertTrue();
      expect(shellTopVisible(TAB_DISCOVER, true, false, false, true)).assertFalse();
      expect(shellTopVisible(TAB_SETTINGS, true, true, true, true)).assertFalse();
    });

    it('reads_a_fresh_snapshot_from_the_current_window', 0, () => {
      const m: ShellMetrics = shellMetrics();
      expect(m.hdsMainTitleHeight).assertEqual(56);
      expect(m.windowHeight > 0).assertTrue();
      expect(m.navHeight > 0).assertTrue();
    });
  });
}
