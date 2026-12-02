#!/usr/bin/env node
const assert = require('node:assert/strict');
const path = require('node:path');
const { test } = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');

const source = path.resolve(__dirname, '../entry/src/main/ets');
const { ResponsiveLayout } = loader()(path.join(source, 'util/ResponsiveLayout.ets'));
const { FoldGeometry, FoldRect, FoldRegion } = loader()(path.join(source, 'util/FoldGeometry.ets'));
const { ScrollAnchor } = loader()(path.join(source, 'util/ScrollAnchor.ets'));

test('discover grid adapts at narrow and wide breakpoints', () => {
  assert.equal(ResponsiveLayout.discoverColumns(320), 2);
  assert.equal(ResponsiveLayout.discoverColumns(360), 3);
  assert.equal(ResponsiveLayout.discoverColumns(719), 3);
  assert.equal(ResponsiveLayout.discoverColumns(720), 4);
});

test('library masonry and square grids preserve usable tile widths', () => {
  assert.equal(ResponsiveLayout.libraryColumns(320, false), 1);
  assert.equal(ResponsiveLayout.libraryColumns(320, true), 2);
  assert.equal(ResponsiveLayout.libraryColumns(600, false), 3);
  assert.equal(ResponsiveLayout.libraryColumns(600, true), 4);
  assert.equal(ResponsiveLayout.libraryColumns(840, false), 4);
  assert.equal(ResponsiveLayout.libraryColumns(840, true), 6);
});

test('fold crease direction prefers axis ratio and never flips on near-square data', () => {
  assert.equal(FoldGeometry.vertical(40, 600, 800), true);
  assert.equal(FoldGeometry.vertical(600, 40, 800), false);
  // 接近正方形：按视口覆盖率兜底，窄带在宽屏上判为竖折痕。
  assert.equal(FoldGeometry.vertical(60, 80, 800), true);
  assert.equal(FoldGeometry.vertical(500, 480, 800), false);
  assert.equal(FoldGeometry.vertical(0, 0, 800), false);
});

test('crease thickness clamps abnormal values to the thin edge', () => {
  assert.equal(FoldGeometry.clampThickness(12, 800), 12);
  assert.equal(FoldGeometry.clampThickness(400, 800), 8);
  assert.equal(FoldGeometry.clampThickness(12, 0), 0);
});

test('horizontal crease region keeps its width and clamps the band height', () => {
  const rect = new FoldRect();
  rect.left = 0; rect.top = 500; rect.width = 800; rect.height = 30;
  const region = FoldGeometry.region(rect, 800, 1000);
  assert.equal(region.known, true);
  assert.equal(region.horizontal, true);
  assert.equal(region.vertical, false);
  assert.equal(region.top, 500);
  assert.equal(region.height, 30);
  assert.equal(region.width, 800);
});

test('vertical crease region clamps width instead of height', () => {
  const rect = new FoldRect();
  rect.left = 790; rect.top = 0; rect.width = 20; rect.height = 1000;
  const region = FoldGeometry.region(rect, 1600, 1000);
  assert.equal(region.known, true);
  assert.equal(region.vertical, true);
  assert.equal(region.width, 20);
  assert.equal(region.height, 1000);
  assert.equal(FoldGeometry.region(new FoldRect(), 800, 1000).known, false);
});

test('split anchors to the crease edges with 16vp and 40vp content gaps', () => {
  const rect = new FoldRect();
  rect.left = 0; rect.top = 500; rect.width = 800; rect.height = 30;
  const region = FoldGeometry.region(rect, 800, 1000);
  const split = FoldGeometry.split(region, 1000);
  assert.equal(split.upperBottom, 500 - 16);
  assert.equal(split.lowerTop, 530 + 40);
});

test('split falls back to the screen midline without crease data', () => {
  const split = FoldGeometry.split(new FoldRegion(), 1000);
  assert.equal(split.upperBottom, 500 - 16);
  assert.equal(split.lowerTop, 500 + 40);
});

test('vertical crease does not split the page into upper and lower halves', () => {
  const region = new FoldRegion();
  region.known = true; region.vertical = true; region.horizontal = false;
  const split = FoldGeometry.split(region, 1000);
  assert.equal(split.upperBottom, 1000);
  assert.equal(split.lowerTop, 0);
});

test('scroll anchor restores the row key after a grid rebuild', () => {
  const before = ['image|a', 'image|b', 'image|c'];
  assert.equal(ScrollAnchor.keyAt(before, 1), 'image|b');
  assert.equal(ScrollAnchor.keyAt(before, -1), '');
  assert.equal(ScrollAnchor.keyAt(before, 9), '');
  // 列数变化后行顺序可能不同，按 key 找回新下标。
  const after = ['image|c', 'image|a', 'image|b', 'image|d'];
  assert.equal(ScrollAnchor.indexOf(after, 'image|b'), 2);
  assert.equal(ScrollAnchor.indexOf(after, ''), -1);
  assert.equal(ScrollAnchor.indexOf(after, 'image|missing'), -1);
});
