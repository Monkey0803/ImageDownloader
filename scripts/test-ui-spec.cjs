const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { test } = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');
const root = path.resolve(__dirname, '..');
const load = loader();
const { ResponsiveLayout: ui } = load(path.join(root, 'entry/src/main/ets/util/ResponsiveLayout.ets'));
const { Font, Control, Layout } = load(path.join(root, 'entry/src/main/ets/theme/UiValues.ets'));

test('UI details stack before large text loses space to thumbnails and setting controls', () => {
  assert.equal(ui.stackedDetails(320, 1), false);
  for (const width of [320, 360, 442]) assert.equal(ui.stackedDetails(width, 2), true);
  assert.equal(ui.stackedDetails(320, 1.3), true);
  assert.equal(ui.stackedDetails(600, 2), false);
  assert.equal(ui.stackedDetails(840, 2), false);
  assert.equal(ui.stackedDetails(0, 2), false);
});

test('UI generated values and prototype palette match owning resources', () => {
  execFileSync(process.execPath, ['scripts/sync-ui-tokens.cjs', '--check'], { cwd: root });
});

test('UI overlays fit narrow, wide and cutout windows without minimum-width overflow', () => {
  for (const width of [240, 320, 360, 600, 840]) {
    for (const [left, right] of [[0, 0], [44, 0], [20, 40]]) {
      for (const maximum of [Control.dialogMax, Control.sheetMax, Control.noticeMax]) {
        const size = ui.overlayWidth(width, left, right, maximum);
        assert.ok(size >= 0 && size <= maximum);
        assert.ok(size + left + right + 24 <= width);
      }
    }
  }
  assert.equal(ui.overlayWidth(720, 0, 0, Control.noticeMax), 560);
  assert.equal(ui.overlayWidth(120, 80, 60, Control.dialogMax), 0);
});

test('UI sheet maximum follows keyboard and actual usable height', () => {
  assert.equal(ui.sheetHeight(800, 24, 20, 0), 680.4);
  assert.ok(Math.abs(ui.sheetHeight(800, 24, 20, 300) - 428.4) < 0.001);
  assert.equal(ui.sheetHeight(300, 40, 20, 400), 0);
  assert.equal(ui.centeredSheet(599), false);
  assert.equal(ui.centeredSheet(600), true);
});

test('UI margins and capped tab width adapt across all acceptance widths', () => {
  assert.deepEqual([320, 360, 600, 840].map(ui.pagePadding), [12, 12, 16, 24]);
  for (const width of [320, 360, 600, 840]) {
    const margin = ui.tabSideMargin(width, 0, 0);
    assert.ok(width - margin * 2 <= Layout.tabBarWidth);
    assert.ok(margin >= ui.pagePadding(width));
    assert.equal(ui.tabBarWidth(width, 0, 0), 240);
    for (const scale of [1, 1.3, 2]) {
      const actual = ui.tabBarWidth(width, 0, 0, scale);
      assert.equal(actual + ui.tabSideMargin(width, 0, 0, scale) * 2, width);
      assert.ok(actual / 4 >= Font.tab * 2 * scale + 16, 'labels retain horizontal space');
      assert.ok(actual <= width - ui.pagePadding(width) * 2);
    }
    assert.equal(ui.tabBarWidth(width, 0, 0, 2), 256);
  }
  assert.ok(ui.tabSideMargin(600, 130, 0) >= 130);
  assert.equal(Control.height, 48);
  assert.equal(Font.body, 14);
  assert.ok(Font.caption >= 12 && Font.tab >= 12 && Font.chip >= 12);
  for (const key of ['titleLine', 'bodyLine', 'auxLine', 'captionLine']) assert.match(Font[key], /fp$/);
});

test('UI segment widths reserve actual glyph space at default and large font scales', () => {
  for (const scale of [1, 1.3, 2]) {
    const labels = ['全部', '图片文字'];
    const width = ui.segmentWidth(labels, Font.aux, 12, scale);
    assert.ok((width - 10) / 2 >= 4 * Font.aux * scale + 24);
    assert.ok(ui.segmentWidth(['图片', '压缩包'], Font.aux, 12, scale) > 100);
  }
  assert.equal(ui.segmentWidth([], Font.aux, 12, 2), 0);
});

test('UI font scaling is explicitly enabled and presentation fonts use shared tokens', () => {
  const config = JSON.parse(fs.readFileSync(path.join(root,
    'AppScope/resources/base/profile/configuration.json'), 'utf8')).configuration;
  assert.equal(config.fontSizeScale, 'followSystem');
  assert.equal(config.fontSizeMaxScale, '2');
  for (const folder of ['view', 'pages']) {
    for (const file of fs.readdirSync(path.join(root, 'entry/src/main/ets', folder), { recursive: true })) {
      if (!file.endsWith('.ets')) continue;
      const source = fs.readFileSync(path.join(root, 'entry/src/main/ets', folder, file), 'utf8');
      // The lock emoji is an illustration, not UI text. Editor stroke/swatches remain media geometry.
      const text = source.replace("Text('🔒').fontSize(48)", '');
      assert.doesNotMatch(text, /\.fontSize\(\d/, file + ': raw UI font size');
      assert.doesNotMatch(text, /\.(?:min|max)FontSize\((?:[0-9]|1[01])\)/, file + ': shrinks UI text below 12fp');
    }
  }
});

test('UI reduced-motion subscription updates duration and releases the same callback', () => {
  let callback, released;
  const loadMotion = loader({ '@kit.AccessibilityKit': { accessibility: {
    isAnimationReduceEnabledSync: () => false,
    onAnimationReduceStateChange: cb => { callback = cb; },
    offAnimationReduceStateChange: cb => { released = cb; }
  } } });
  const { uiMotion } = loadMotion(path.join(root, 'entry/src/main/ets/service/UiMotionController.ets'));
  uiMotion.attach();
  assert.equal(uiMotion.duration(200), 200);
  callback(true);
  assert.equal(uiMotion.duration(200), 0);
  uiMotion.detach();
  assert.equal(released, callback);
});

function luminance(hex) {
  const rgb = hex.replace('#', '').slice(-6).match(/../g).map(v => parseInt(v, 16) / 255)
    .map(v => v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4);
  return rgb[0] * 0.2126 + rgb[1] * 0.7152 + rgb[2] * 0.0722;
}
test('UI themes share resource names and opaque text pairs meet 4.5:1 contrast', () => {
  const palettes = ['base', 'dark'].map(theme => Object.fromEntries(JSON.parse(fs.readFileSync(
    path.join(root, 'entry/src/main/resources', theme, 'element/color.json'), 'utf8')).color.map(c => [c.name, c.value])));
  assert.deepEqual(Object.keys(palettes[0]).sort(), Object.keys(palettes[1]).sort());
  for (const palette of palettes) {
    for (const [fg, bg] of [
      ['font_primary', 'bg'], ['font_secondary', 'bg'], ['font_secondary', 'card'],
      ['font_secondary', 'card_sunken'], ['font_on_primary', 'primary_button'],
      ['brand', 'card'], ['bg', 'warning'], ['bg', 'confirm'], ['confirm', 'chip_ok_bg'], ['alert', 'chip_alert_bg'], ['warning', 'chip_warn_bg']
    ]) {
      const values = [luminance(palette[fg]), luminance(palette[bg])].sort((a, b) => a - b);
      assert.ok((values[1] + 0.05) / (values[0] + 0.05) >= 4.5, fg + ' on ' + bg);
    }
  }
});


test('compact control geometry restores original button sizes while retaining large text', () => {
  assert.equal(ui.buttonHeight(false, 1), 40);
  assert.equal(ui.buttonHeight(true, 1), 32);
  assert.equal(ui.buttonHeight(false, 2), 54);
  assert.equal(ui.buttonHeight(true, 2), 44);
  assert.equal(Control.iconButton, 40);
  assert.equal(Control.pictureSelection, 36);
  assert.equal(Control.editorTool, 44);
  assert.equal(ui.segmentItemHeight(true, 1), 28);
  assert.equal(ui.segmentItemHeight(true, 2), 40);
});

test('compact headers, fields and navigation reserve scaled text height', () => {
  assert.equal(ui.titleHeight(false, 1), 48);
  assert.equal(ui.titleHeight(true, 1), 64);
  assert.equal(ui.fieldHeight(1), 48);
  assert.equal(ui.fieldHeight(2), 56);
  assert.equal(ui.searchHeight(1), 40);
  assert.equal(ui.settingSelectHeight(1), 32);
  assert.equal(ui.searchHeight(2), 48);
  assert.equal(ui.settingSelectHeight(2), 48);
  assert.equal(ui.navHeight(1), 56);
  assert.equal(ui.navHeight(2), 64);
  for (const scale of [1, 1.3, 2]) {
    assert.ok(ui.titleHeight(true, scale) >= 28 * scale + 18 * scale + 18);
    assert.ok(ui.searchHeight(scale) >= 20 * scale + 8);
    assert.ok(ui.settingSelectHeight(scale) >= 20 * scale + 8);
    assert.ok(ui.navHeight(scale) >= 20 + 2 + 16 * scale + 8);
  }
});
