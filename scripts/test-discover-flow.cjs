#!/usr/bin/env node
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');

const source = path.resolve(__dirname, '../entry/src/main/ets');
const ets = name => path.join(source, name + '.ets');
const load = loader();
const { PictureItem } = load(ets('model/Models'));
const { DiscoverFlowRow, DiscoverFlowRows } = load(ets('viewmodel/DiscoverFlowRows'));

function rows(count) {
  const result = [];
  const header = new DiscoverFlowRow();
  header.key = 'header'; header.kind = 'header'; result.push(header);
  for (let index = 0; index < count; index++) {
    const picture = new PictureItem();
    picture.uid = 'picture-' + index;
    const row = new DiscoverFlowRow();
    row.key = 'image|' + picture.uid; row.kind = 'image'; row.index = index; row.picture = picture;
    result.push(row);
  }
  return result;
}

for (const count of [200, 500, 1000]) {
  test('lazy discover data source keeps stable order for ' + count + ' pictures', () => {
    const sourceRows = new DiscoverFlowRows();
    const started = performance.now();
    sourceRows.replace(rows(count));
    assert.equal(sourceRows.totalCount(), count + 1);
    assert.equal(sourceRows.getData(1).key, 'image|picture-0');
    assert.equal(sourceRows.getData(count).key, 'image|picture-' + (count - 1));
    assert.ok(performance.now() - started < 1000);
  });
}

test('discover result UI uses a sliding lazy WaterFlow instead of nested eager loops', () => {
  const screen = fs.readFileSync(ets('view/screens/DiscoverScreen'), 'utf8');
  assert.match(screen, /WaterFlowLayoutMode\.SLIDING_WINDOW/);
  assert.match(screen, /LazyForEach\(this\.discover\.flowRows/);
  assert.doesNotMatch(screen, /chunkRows|fillerCells/);
});

test('settings version comes from the installed bundle', () => {
  const screen = fs.readFileSync(ets('view/screens/SettingsScreen'), 'utf8');
  assert.match(screen, /getBundleInfoForSelfSync/);
  assert.doesNotMatch(screen, /图片下载管理 · 1\.0\.0/);
});
