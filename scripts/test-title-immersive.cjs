const assert = require('node:assert/strict');
const path = require('node:path');
const { test } = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');
const source = path.resolve(__dirname, '../entry/src/main/ets');

function titleGeometry() {
  const safeArea = { fontScale: 1 };
  const tokens = loader()(path.join(source, 'theme/UiValues.ets'));
  const load = loader({
    '@kit.ArkUI': {},
    [path.join(source, 'theme/Tokens.ets')]: tokens,
    [path.join(source, 'service/SafeAreaController.ets')]: { safeArea }
  });
  return { safeArea, tokens, metrics: load(path.join(source, 'theme/Metrics.ets')).ScreenMetrics };
}

test('HDS title moves scaled captions out of the fixed MINI slot without shrinking text', () => {
  const { safeArea, tokens: { Font }, metrics } = titleGeometry();
  for (const scale of [1, 1.3, 2]) {
    safeArea.fontScale = scale;
    const titleLine = Number.parseFloat(Font.titleLine) * scale;
    const captionLine = Number.parseFloat(Font.subtitleLine) * scale;
    assert.ok(titleLine <= metrics.hdsMainTitleHeight(), 'full size title fits fixed slot');
    if (metrics.rootInlineCaption()) {
      assert.ok(titleLine + 2 + captionLine <= metrics.hdsMainTitleHeight());
      assert.equal(metrics.rootTitleHeight(true), metrics.hdsMainTitleHeight());
    } else {
      assert.ok(metrics.rootTitleHeight(true) - metrics.hdsMainTitleHeight() >= captionLine);
    }
    assert.equal(metrics.rootTitleHeight(false), metrics.hdsMainTitleHeight());
  }
});

test('HDS root header, list origin and safe area use the same geometry for captions and gallery controls', () => {
  const { safeArea, tokens: { Layout, Space }, metrics } = titleGeometry();
  for (const scale of [1, 1.3, 2]) {
    safeArea.fontScale = scale;
    for (const safeTop of [0, 24, 44]) {
      assert.equal(metrics.topInsetForSettings(safeTop), safeTop + Layout.tbLayerNormal + Layout.tbGap,
        'settings keeps the same default content origin after adopting the HDS 56vp title');
      for (const caption of [false, true]) {
        assert.equal(metrics.topInset(safeTop, caption),
          safeTop + metrics.rootTitleHeight(caption) + Layout.tbGap);
      }
      const headerHeight = metrics.rootTitleHeight(false) + Space.s8 + metrics.libraryHeaderHeight();
      assert.equal(metrics.topInsetWithHeader(safeTop, metrics.libraryHeaderHeight()),
        safeTop + headerHeight + Layout.tbGap);
    }
  }
});

test('HDS material off disables ordinary blur as well as immersive material', () => {
  const fs = require('node:fs');
  const ts = require('./lib/typescript.cjs');
  const text = fs.readFileSync(path.join(source, 'view/shell/ShellStyle.ets'), 'utf8');
  const start = text.indexOf('export function shellTitleStyle(');
  const end = text.indexOf('/** 任务控件浮在 HDS 标题之上', start);
  const code = ts.transpileModule(text.slice(start, end)
    .replace('export function shellTitleStyle', 'function shellTitleStyle'), {}).outputText;
  const disabled = 0, adaptive = 2;
  let supported = true;
  const titleStyle = new Function('MaterialController', 'hdsMaterial', 'Palette', 'BlurStrategy',
    'ScrollEffectType', 'LengthMetrics', 'Color', code + '; return shellTitleStyle;')(
    { hdsParams: (type, level, enabled) => ({ materialType: supported && enabled ? 1 : 0 }) },
    { MaterialType: { NONE: 0 } }, { bg: 'opaque-page', titleGlass: 'title-glass' },
    { DISABLE: disabled, ADAPTIVE: adaptive },
    { GRADIENT_BLUR: 'gradient', COMMON_BLUR: 'common', IMMERSIVE_GRADIENT_BLUR: 'immersive-gradient' },
    { vp: value => value }, { Transparent: 'clear' });
  const settings = { materialType: 'adaptive', materialLevel: 'auto' };
  let plan = { wantsTitleGlass: true, titleMaterial: true };
  assert.deepEqual(titleStyle(plan, settings, false, true, -268).scrollEffectOpts, {
    enableScrollEffect: true, scrollEffectType: 'immersive-gradient',
    blurEffectiveStartOffset: -268, blurEffectiveEndOffset: -248
  });
  // 静止态透明，滚动后才露出半透明玻璃背板。
  assert.equal(titleStyle(plan, settings, false, true).originalStyle.backgroundStyle.backgroundColor, 'clear');
  assert.equal(titleStyle(plan, settings, false, true).scrollEffectStyle.backgroundStyle.backgroundColor, 'title-glass');
  assert.equal(titleStyle(plan, settings, false, true).originalStyle.backgroundStyle.maskExtraHeight, 0);
  assert.equal(titleStyle(plan, settings, false, true).scrollEffectStyle.backgroundStyle.maskExtraHeight, 0);
  assert.equal(titleStyle(plan, settings, false, true).blurStrategy, adaptive);
  assert.equal(titleStyle(plan, settings, false, true).scrollEffectOpts.scrollEffectType, 'immersive-gradient');

  const expectations = {
    'user-off': { surface: 'opaque-page', blur: disabled, material: false, scroll: true },
    unsupported: { surface: 'title-glass', blur: adaptive, material: false, scroll: true },
    privacy: { surface: 'opaque-page', blur: disabled, material: false, scroll: true }
  };
  for (const reason of Object.keys(expectations)) {
    const expected = expectations[reason];
    supported = reason !== 'unsupported';
    plan = { wantsTitleGlass: reason !== 'user-off', titleMaterial: reason !== 'user-off' };
    for (const scroll of [true, false]) {
      const style = titleStyle(plan, settings, reason === 'privacy', scroll);
      assert.equal(style.systemMaterialEffect.materialType, 0, reason);
      assert.equal(style.blurStrategy, expected.blur, reason);
      assert.equal(style.thermoCtrl, expected.material, reason);
      assert.equal(style.scrollEffectStyle.backgroundStyle.backgroundColor, expected.surface, reason);
      if (scroll) {
        assert.equal(style.originalStyle.backgroundStyle.backgroundColor, 'clear', reason);
        assert.equal(style.scrollEffectOpts.scrollEffectType, 'common', reason);
        assert.equal(style.scrollEffectOpts.enableScrollEffect, expected.scroll, reason);
      } else {
        // 无滚动容器的子页直接使用滚动后的样式。
        assert.equal(style.originalStyle.backgroundStyle.backgroundColor, expected.surface, reason);
      }
    }
  }
});

test('component-window HDS title does not add a second system top inset', () => {
  const fs = require('node:fs');
  const ts = require('./lib/typescript.cjs');
  const text = fs.readFileSync(path.join(source, 'view/shell/ShellRoot.ets'), 'utf8');
  const start = text.indexOf('  private rootTitleOptions(');
  const end = text.indexOf('  @Builder', start);
  const code = ts.transpileModule(text.slice(start, end).replace('private rootTitleOptions',
    'function rootTitleOptions'), {}).outputText;
  const options = new Function('LengthMetrics', 'ScreenMetrics', 'SCREEN_INSETS', 'BottomBuilderShowType',
    'shellTitleStyle', code + '; return rootTitleOptions;')({ vp: value => value },
    { sideInset: value => value + 12, hdsMainTitleHeight: () => 56 },
    { safeLeft: 0, safeRight: 0 }, { DIRECTLY_SHOW: 0 }, () => ({})).call({
      shell: {
        shellPlan: () => ({}), settings: {}, device: { peeking: false },
        rootScrollStart: () => -160, rootHeaderHeight: () => 112
      }
    });
  // The normal window already lays root and child native titles below the status bar.
  assert.doesNotMatch(text, /avoidLayoutSafeArea:\s*true/);
  assert.equal(options.avoidLayoutSafeArea, false);
  assert.equal(options.enableComponentSafeArea, false);
  assert.equal(options.content.bottomBuilder.height, 56);
});
