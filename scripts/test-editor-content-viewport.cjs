const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const ts = require('./lib/typescript.cjs');
const { loader } = require('./lib/arkts-test-loader.cjs');
const root = path.resolve(__dirname, '../entry/src/main/ets');
const { ResponsiveLayout } = loader()(path.join(root, 'util/ResponsiveLayout.ets'));
const source = fs.readFileSync(path.join(root, 'pages/ImageEditor.ets'), 'utf8');
const start = source.indexOf('  private hoverSplit()');
const end = source.indexOf('  @Builder', start);
const compiled = ts.transpileModule('class EditorGeometry { contentHeight = 0; contentTop = 0; '
  + 'headerHeight = 0; toolsHeight = 0; ' + source.slice(start, end) + ' }', {}).outputText;

function harness({ windowHeight = 720, safeTop = 39, safeBottom = 28, captionTop = 0 } = {}) {
  const insets = { safeTop, safeBottom, captionTop };
  const fold = { hoverSplit: () => false, viewportHeight: windowHeight, upperBottom: () => 350, lowerTop: () => 370 };
  const Geometry = new Function('foldState', 'ScreenMetrics', 'SCREEN_INSETS', 'Space', 'ResponsiveLayout',
    compiled + '; return EditorGeometry;')(fold, { height: () => windowHeight }, insets,
    { s8: 8, s12: 12 }, ResponsiveLayout);
  return { geometry: new Geometry(), fold, insets };
}

test('editor uses the component viewport before its first area callback', () => {
  const { geometry } = harness();
  assert.equal(geometry.viewportHeight(), 653);
  assert.equal(geometry.headerTopPadding(), 12);
  assert.equal(geometry.toolsBottomPadding(), 8);
});

test('safe-area layout and full-window layout place editor canvas and tool content at the same physical bounds', () => {
  for (const scale of [1, 1.3]) {
    const full = harness().geometry, component = harness().geometry;
    const header = 32 * scale + 12, tools = Math.min(180, 100 * scale + 8);
    full.contentHeight = 720; full.contentTop = 0;
    full.headerHeight = header + 39; full.toolsHeight = tools + 28;
    component.contentHeight = 653; component.contentTop = 39;
    component.headerHeight = header; component.toolsHeight = tools;
    assert.equal(full.layoutTop() + full.headerHeight + 8,
      component.layoutTop() + component.headerHeight + 8);
    assert.ok(Math.abs(full.canvasFillHeight() - component.canvasFillHeight()) < 0.001);
    const fullTools = full.layoutTop() + full.headerHeight + 16 + full.canvasFillHeight();
    const componentTools = component.layoutTop() + component.headerHeight + 16 + component.canvasFillHeight();
    assert.ok(Math.abs(fullTools - componentTools) < 0.001);
    assert.ok(Math.abs(fullTools + full.toolsHeight - full.toolsBottomPadding()
      - (componentTools + component.toolsHeight - component.toolsBottomPadding())) < 0.001);
    assert.equal(component.toolsBottomPadding(), 8);
  }
});

test('large-font maximum tool panel remains inside the safe content frame', () => {
  const full = harness().geometry, component = harness().geometry;
  full.contentHeight = 720; full.headerHeight = 115;
  component.contentTop = 39; component.contentHeight = 653; component.headerHeight = 76;
  full.toolsHeight = component.toolsHeight = 180;
  assert.equal(full.toolsMaxHeight(), 180);
  assert.equal(component.toolsMaxHeight(), 180);
  const toolTop = view => view.layoutTop() + view.headerHeight + 16 + view.canvasFillHeight();
  assert.equal(toolTop(full) + full.toolsHeight, 720);
  assert.equal(toolTop(component) + component.toolsHeight, 692);
  assert.equal(toolTop(full) + full.toolsHeight - full.toolsBottomPadding(),
    toolTop(component) + component.toolsHeight - component.toolsBottomPadding());
});

test('short and folded content frames cap tools to the actual remaining viewport', () => {
  const h = harness({ windowHeight: 360 }), view = h.geometry;
  view.contentTop = 39; view.contentHeight = 293; view.headerHeight = 112;
  assert.equal(view.toolsMaxHeight(), 165);
  view.toolsHeight = view.toolsMaxHeight();
  assert.equal(view.canvasFillHeight(), 0);
  assert.equal(view.headerHeight + 16 + view.toolsHeight, view.viewportHeight());
  h.fold.hoverSplit = () => true;
  h.fold.upperBottom = () => 170;
  h.fold.lowerTop = () => 190;
  assert.equal(view.toolsMaxHeight(), 142);
  view.toolsHeight = view.toolsMaxHeight();
  assert.equal(view.headerHeight + view.canvasHeight() + view.creaseGapHeight()
    + view.toolsHeight + 24, view.viewportHeight());
  h.fold.upperBottom = () => 130;
  assert.equal(view.canvasHeight(), 0);
  assert.equal(view.toolsMaxHeight(), 113);
  view.toolsHeight = view.toolsMaxHeight();
  assert.equal(view.headerHeight + view.canvasHeight() + view.creaseGapHeight()
    + view.toolsHeight + 24, view.viewportHeight());
});

test('fold regions are translated from window coordinates into the editor content frame', () => {
  const full = harness().geometry, component = harness().geometry;
  full.contentHeight = 720; full.headerHeight = 83;
  component.contentTop = 39; component.contentHeight = 653; component.headerHeight = 44;
  assert.equal(full.canvasHeight(), component.canvasHeight());
  assert.equal(full.creaseGapHeight(), component.creaseGapHeight());
  assert.equal(component.upperRegionHeight(), 311);
  assert.equal(ResponsiveLayout.contentBoundary(10, 39, 653), 0);
  assert.equal(ResponsiveLayout.contentBoundary(1000, 39, 653), 653);
});

test('floating caption and hidden system bars contribute only their unhandled insets', () => {
  const floating = harness({ captionTop: 37, safeTop: 0 }).geometry;
  floating.contentTop = 37; floating.contentHeight = 655;
  assert.equal(floating.headerTopPadding(), 12);
  assert.equal(floating.toolsBottomPadding(), 8);
  const hidden = harness({ safeTop: 0, safeBottom: 0 }).geometry;
  hidden.contentTop = 0; hidden.contentHeight = 720;
  assert.equal(hidden.viewportHeight(), 720);
  assert.equal(hidden.headerTopPadding(), 12);
  assert.equal(hidden.toolsBottomPadding(), 8);
});
