const assert = require('node:assert/strict');
const path = require('node:path');
const test = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');

const source = path.resolve(__dirname, '../entry/src/main/ets');
const { PreviewTransition } = loader()(path.join(source, 'util/PreviewTransition.ets'));

test('preview shared transition IDs are stable and empty IDs opt out', () => {
  assert.equal(PreviewTransition.sharedId('download-42'), 'preview-image:download-42');
  assert.equal(PreviewTransition.sharedId('  download-42  '), 'preview-image:download-42');
  assert.equal(PreviewTransition.sharedId(''), '');
  assert.equal(PreviewTransition.sharedId('   '), '');
});
