const assert = require('node:assert/strict');
const path = require('node:path');
const { test } = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');
const source = path.resolve(__dirname, '../entry/src/main/ets');

function harness() {
  const handlers = new Map();
  let status = 1, systemVisible = true, decorVisible = true;
  const empty = { top: 0, left: 0, width: 0, height: 0 };
  const target = {
    getWindowStatus: () => status, getWindowDecorVisible: () => decorVisible,
    getWindowDecorHeight: () => 37, // SDK returns vp, not px.
    getWindowProperties: () => ({ windowRect: { left: 0, top: 0, width: 1200, height: 1600 } }),
    getUIContext: () => ({ px2vp: value => value / 2 }),
    getWindowAvoidArea: type => ({ visible: type === 0 && systemVisible,
      topRect: type === 0 ? { ...empty, height: 80 } : empty, bottomRect: empty, leftRect: empty, rightRect: empty }),
    on: (name, callback) => { handlers.set(name, callback); },
    off: (name, callback) => { assert.equal(handlers.get(name), callback); handlers.delete(name); }
  };
  const load = loader({
    '@kit.ArkUI': { window: { WindowStatusType: { FULL_SCREEN: 1, MAXIMIZE: 2, FLOATING: 4 },
      AvoidAreaType: { TYPE_SYSTEM: 0, TYPE_NAVIGATION_INDICATOR: 1, TYPE_SYSTEM_GESTURE: 2, TYPE_CUTOUT: 3, TYPE_KEYBOARD: 4 } } },
    '@kit.PerformanceAnalysisKit': { hilog: { error() {} } },
    [path.join(source, 'theme/Tokens.ets')]: { Layout: { tbLayerNormal: 48, tabBarHeight: 56, tabBarTopPad: 8 },
      Space: { s12: 12 } }
  });
  const { safeArea } = load(path.join(source, 'service/SafeAreaController.ets'));
  const { ScreenMetrics } = load(path.join(source, 'theme/Metrics.ets'));
  safeArea.attach(target);
  return { safeArea, ScreenMetrics, handlers,
    change(mode, visible = false, decor = true) {
      status = mode; systemVisible = visible; decorVisible = decor;
      handlers.get('windowStatusChange')(mode);
    } };
}

test('immersive preview avoids floating caption in vp even after status bars disappear', () => {
  const h = harness();
  assert.equal(h.safeArea.safeTop, 40); assert.equal(h.safeArea.captionTop, 0);
  assert.equal(h.ScreenMetrics.overlayTopInset(), 52);
  h.change(4);
  assert.equal(h.safeArea.safeTop, 0); assert.equal(h.safeArea.captionTop, 37);
  assert.equal(h.ScreenMetrics.overlayTopInset(), 49);
  assert.equal(h.safeArea.windowWidthVp, 600);
});

test('caption is cleared when fullscreen/hidden and window listeners are released', () => {
  const h = harness(); h.change(2); assert.equal(h.safeArea.captionTop, 37);
  h.change(4, false, false); assert.equal(h.safeArea.captionTop, 0);
  h.change(1, true); assert.equal(h.safeArea.captionTop, 0);
  h.safeArea.detach(); assert.equal(h.handlers.size, 0); assert.equal(h.safeArea.captionTop, 0);
});


test('font updates refresh cached bottom clearance without a window resize', () => {
  const h = harness();
  assert.equal(h.safeArea.contentBottomInsetVp, 64);
  h.safeArea.updateFontScale(2);
  assert.equal(h.safeArea.contentBottomInsetVp, 72);
  assert.equal(h.ScreenMetrics.tabBarSpace(0), 72);
  h.safeArea.updateFontScale(Number.NaN);
  assert.equal(h.safeArea.fontScale, 1);
  assert.equal(h.safeArea.contentBottomInsetVp, 64);
});
