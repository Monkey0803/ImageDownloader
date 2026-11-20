#!/usr/bin/env node
const assert = require('node:assert/strict');
const path = require('node:path');
const { test } = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');

const source = path.resolve(__dirname, '../entry/src/main/ets');
const { ResponsiveLayout } = loader()(path.join(source, 'util/ResponsiveLayout.ets'));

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
