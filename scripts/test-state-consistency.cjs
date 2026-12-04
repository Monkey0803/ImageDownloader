const path = require('node:path');
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');
const source = path.resolve(__dirname, '../entry/src/main/ets');
const ets = name => path.join(source, name + '.ets');
const { ScrollAnchorRestorer } = loader()(ets('util/ScrollAnchor'));
const { DownloadAvailability, DownloadAvailabilityCache } = loader()(ets('service/DownloadAvailability'));

function anchorHarness() {
  let next = 0;
  const timers = new Map(), calls = [];
  const anchor = new ScrollAnchorRestorer(action => { timers.set(++next, action); return next; }, id => timers.delete(id));
  const rows = { keys: ['a', 'b', 'c'], totalCount() { return this.keys.length; }, getKey(i) { return this.keys[i]; } };
  return { anchor, rows, calls, timers, scroll: i => calls.push(i),
    flush() { const actions = [...timers.values()]; timers.clear(); actions.forEach(action => action()); } };
}

test('anchor restoration resolves the latest keys and supports index zero', () => {
  const h = anchorHarness();
  h.anchor.restore(h.rows, h.anchor.capture(h.rows, 1), h.scroll);
  h.rows.keys = ['b', 'c', 'a']; h.flush();
  assert.deepEqual(h.calls, [0]); assert.equal(h.anchor.restoring(), false);
});

test('consecutive reflows retain the original anchor and discard superseded callbacks', () => {
  const h = anchorHarness();
  h.anchor.restore(h.rows, h.anchor.capture(h.rows, 1), h.scroll);
  const stale = [...h.timers.values()][0];
  h.rows.keys = ['b', 'a', 'c'];
  const key = h.anchor.capture(h.rows, 1);
  assert.equal(key, 'b');
  h.anchor.restore(h.rows, key, h.scroll); stale();
  assert.equal(h.anchor.restoring(), true); assert.deepEqual(h.calls, []);
  h.rows.keys = ['c', 'a', 'b']; h.flush();
  assert.deepEqual(h.calls, [2]); assert.equal(h.anchor.restoring(), false);
});

test('removed anchors and cancelled page callbacks never scroll', () => {
  const h = anchorHarness();
  h.anchor.restore(h.rows, 'b', h.scroll); h.rows.keys = ['a']; h.flush();
  assert.deepEqual(h.calls, []); assert.equal(h.anchor.restoring(), false);
  h.anchor.restore(h.rows, 'a', h.scroll); const stale = [...h.timers.values()][0];
  h.anchor.cancel(); stale(); h.flush();
  assert.deepEqual(h.calls, []); assert.equal(h.anchor.restoring(), false);
});

test('anchor recovery always releases its guard when scrolling fails', () => {
  const h = anchorHarness(); h.anchor.restore(h.rows, 'a', () => { throw new Error('unmounted'); });
  assert.throws(() => h.flush(), /unmounted/); assert.equal(h.anchor.restoring(), false);
});

test('file availability shares completed, recovering and live-component rules', () => {
  const existing = new Set(['/cover']);
  const item = { path: '/original', status: 'completed', missingRecovery: false,
    kind: 'livephoto', stillPath: '/cover', motionPath: '/motion' };
  const read = () => DownloadAvailability.read(item, p => existing.has(p));
  assert.equal(read().missing, true); assert.equal(read().original, false);
  assert.equal(read().stillPath, '/cover'); assert.equal(read().motionPath, '');
  item.status = 'queued'; item.missingRecovery = true;
  assert.equal(read().missing, false); assert.equal(read().recovering, true);
  existing.add('/original');
  assert.equal(read().original, false, 'incomplete download is not a landed original');
  assert.equal(read().recovering, false);
  item.status = 'completed'; assert.equal(read().original, true);
});

test('availability cache prunes deleted records and refreshes only changed metadata', () => {
  const cache = new DownloadAvailabilityCache(false), checks = [];
  const item = { id: 'a', path: '/a', status: 'completed', kind: 'image',
    stillPath: '', motionPath: '', missingRecovery: false };
  let present = true;
  const exists = path => { checks.push(path); return present; };
  cache.refresh([item], exists); assert.deepEqual(checks, ['/a']); checks.length = 0;
  item.processed = 10; present = false;
  assert.equal(cache.refresh([item], exists).get('a').original, true);
  assert.deepEqual(checks, []);
  assert.equal(cache.refresh([item], exists, true).get('a').missing, true);
  assert.deepEqual(checks, ['/a']); checks.length = 0;
  item.path = '/new'; cache.refresh([item], exists); assert.deepEqual(checks, ['/new']); checks.length = 0;
  item.status = 'queued'; item.missingRecovery = true;
  assert.equal(cache.refresh([item], exists).get('a').recovering, true);
  assert.deepEqual(checks, ['/new']); checks.length = 0;
  cache.refresh([], exists); cache.refresh([item], exists); assert.deepEqual(checks, ['/new']);
  checks.length = 0; cache.invalidate('a'); cache.refresh([item], exists);
  assert.deepEqual(checks, ['/new']);
});

test('invalid anchor indices do not create a pending restore', () => {
  const h = anchorHarness();
  for (const i of [-1, 99]) {
    h.anchor.restore(h.rows, h.anchor.capture(h.rows, i), h.scroll);
    assert.equal(h.anchor.restoring(), false); assert.equal(h.timers.size, 0);
  }
});

function noticeHarness() {
  global.DialogAlignment = { Top: 'top' }; global.BlurStyle = { NONE: 'none' };
  const pending = [], closed = [], fallback = [], rendered = [];
  let top = 100, width = 360;
  const load = loader({
    '@kit.BasicServicesKit': {}, '@kit.ArkUI': {},
    [ets('theme/Tokens')]: { Control: { noticeMax: 560 }, Radius: { r24: 24 }, Shadow: { float: () => ({}) } },
    [ets('theme/SheetStyle')]: { SheetStyle: { background: () => undefined, dialogMaterial: () => undefined } },
    [ets('theme/Metrics')]: { ScreenMetrics: { overlayWidth: maximum => Math.min(maximum, Math.max(0, width - 32)) } }
  });
  const { NoticeDialogLatch } = load(ets('util/NoticeDialog'));
  const latch = new NoticeDialogLatch();
  const ui = { getPromptAction: () => ({
    openCustomDialog: options => new Promise((resolve, reject) => pending.push({ options, resolve, reject })),
    closeCustomDialog: id => closed.push(id)
  }) };
  latch.bind(ui, () => rendered.push(latch.text), () => top, text => fallback.push(text));
  return { latch, pending, closed, fallback, rendered,
    layout: (t, w) => { top = t; width = w; } };
}
const settle = async () => { await Promise.resolve(); await Promise.resolve(); };

test('notice resume closes a stale pending open and uses the current position and width', async () => {
  const h = noticeHarness(); h.latch.present('first');
  h.latch.suspend(); h.layout(250, 720); h.latch.resume();
  assert.equal(h.pending.length, 1, 'only one platform open may be in flight');
  h.pending[0].resolve(1); await settle();
  assert.deepEqual(h.closed, [1]); assert.equal(h.pending.length, 2);
  assert.equal(h.pending[1].options.offset.dy, 250); assert.equal(h.pending[1].options.width, 560);
  h.pending[1].resolve(2); await settle();
  h.pending[0].options.onDidDisappear(); h.latch.dismiss();
  assert.deepEqual(h.closed, [1, 2], 'late disappearance cannot clear the newer dialog id');
});

test('pending replacements coalesce to the latest text and action', async () => {
  const h = noticeHarness(); h.latch.present('first'); h.latch.present('second'); h.latch.present('latest', 'library');
  h.pending[0].resolve(1); await settle();
  assert.equal(h.pending.length, 2); h.pending[1].options.builder();
  assert.deepEqual(h.rendered, ['latest']); assert.equal(h.latch.label(), '查看');
  h.pending[1].resolve(2); await settle(); h.latch.release();
  assert.deepEqual(h.closed, [1, 2]);
});

test('pending relayout retries after a stale rejection without showing fallback', async () => {
  const h = noticeHarness(); h.latch.present('first'); h.layout(300, 500); h.latch.relayout();
  h.pending[0].reject({ code: 1 }); await settle();
  assert.equal(h.pending.length, 2); assert.equal(h.pending[1].options.offset.dy, 300);
  assert.deepEqual(h.fallback, []);
});

for (const operation of ['dismiss', 'suspend', 'release']) {
  test('notice ' + operation + ' suppresses late failures and reopens', async () => {
    const h = noticeHarness(); h.latch.present('secret'); h.latch[operation]();
    h.pending[0].reject({ code: 1 }); await settle();
    assert.deepEqual(h.fallback, []); assert.equal(h.pending.length, 1);
    const other = noticeHarness(); other.latch.present('secret'); other.latch[operation]();
    other.pending[0].resolve(7); await settle();
    assert.deepEqual(other.closed, [7]); assert.equal(other.pending.length, 1);
  });
}

test('active notice failures still use the fallback', async () => {
  const h = noticeHarness(); h.latch.present('visible'); h.pending[0].reject({ code: 42 }); await settle();
  assert.deepEqual(h.fallback, ['visible']);
});


test('inline completion updates retain shared state without opening a platform dialog', async () => {
  const h = noticeHarness();
  h.latch.suspend();
  h.latch.present('1 张图片已保存到图库', 'library');
  h.latch.present('2 张图片已保存到图库', 'library');
  assert.equal(h.pending.length, 0);
  assert.equal(h.latch.text, '2 张图片已保存到图库');
  assert.equal(h.latch.label(), '查看');
  h.latch.resume();
  assert.equal(h.pending.length, 1, 'leaving tasks presents the same latest notice');
  h.pending[0].options.builder();
  assert.deepEqual(h.rendered, ['2 张图片已保存到图库']);
  h.pending[0].resolve(1); await settle(); h.latch.release();
});

test('moving an in-flight popup inline closes its stale dialog and dismiss prevents resurrection', async () => {
  const h = noticeHarness();
  h.latch.present('已保存', 'library');
  h.latch.suspend();
  h.pending[0].resolve(7); await settle();
  assert.deepEqual(h.closed, [7]);
  assert.equal(h.pending.length, 1);
  assert.equal(h.latch.text, '已保存');
  h.latch.dismiss();
  h.latch.resume();
  assert.equal(h.latch.text, ''); assert.equal(h.latch.action, '');
  assert.equal(h.pending.length, 1, 'a dismissed inline notice stays dismissed across tab changes');
});
