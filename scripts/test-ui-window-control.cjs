const assert = require('node:assert/strict');
const path = require('node:path');
const { test } = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');

function harness({ denied = false, top = 'EntryAbility', initialStatus = 1, layoutFullScreen = false } = {}) {
  const files = new Map();
  const config = { fontSizeScale: 1 };
  let status = initialStatus, rect = { left: 0, top: 20, width: 960, height: 1800 };
  const requests = [];
  const context = { vp2px: x => x * 2, px2vp: x => x / 2,
    getMaxFontScale: () => 2, isFollowingSystemFontScale: () => true,
    getRouter: () => ({ pushUrl: async options => { requests.push(options); } }) };
  const main = { getUIContext: () => context, getWindowProperties: () => ({ windowRect: rect, isLayoutFullScreen: layoutFullScreen }),
    getWindowStatus: () => status, getWindowLimitsVP: () => ({ minWidth: 320, maxWidth: 1440 }),
    recover: async () => { if (denied) throw new Error('floating unsupported'); if (status === 3) throw new Error('already floating'); status = 3; },
    resizeAsync: async (w, h) => { rect = { ...rect, width: Math.max(640, w), height: h }; },
    moveWindowTo: async (left, top) => { rect = { ...rect, left, top }; },
    maximize: async presentation => { status = presentation === 1 ? 2 : 1; } };
  const application = { setFontSizeScale: scale => { config.fontSizeScale = scale; } };
  const ability = { context: { abilityInfo: { name: top }, config, getApplicationContext: () => application } };
  const native = { OpenMode: { CREATE: 1, WRITE_ONLY: 2, TRUNC: 4 },
    openSync: p => ({ fd: p }), writeSync: (p, text) => { files.set(p, text); }, closeSync() {},
    accessSync: p => files.has(p), readTextSync: p => files.get(p), unlinkSync: p => files.delete(p) };
  const { QaUiWindowControl } = loader({
    '@kit.TestKit': { abilityDelegatorRegistry: { getAbilityDelegator: () => ({ getCurrentTopAbility: async () => ability }) } },
    '@kit.ArkUI': { window: { getLastWindow: async () => main, WindowStatusType: { UNDEFINED: 0, FULL_SCREEN: 1, MAXIMIZE: 2, FLOATING: 3 }, MaximizePresentation: { ENTER_IMMERSIVE: 2, EXIT_IMMERSIVE: 1 } } },
    '@kit.CoreFileKit': { fileIo: native }
  })(path.resolve(__dirname, '../entry/src/ohosTest/ets/testrunner/UiWindowControl.ets'));
  const control = new QaUiWindowControl();
  const execute = command => control.execute({ fontScale: 0, widthVp: 0, heightVp: 0, ids: [], ...command }, '/cache')
    .then(JSON.parse);
  const executeRaw = json => control.execute(JSON.parse(json), '/cache').then(JSON.parse);
  return { execute, executeRaw, files, config, requests };
}

test('UI capture is read-only and reports actual UIContext units', async () => {
  const h = harness(); const actual = await h.execute({ operation: 'ui-inspect' });
  assert.equal(actual.widthVp, 480); assert.equal(actual.pxPerVp, 2);
  assert.equal(actual.layoutFullScreen, false);
  assert.equal(actual.followsSystemFont, true); assert.equal(h.files.size, 0);
  const immersive = await harness({ layoutFullScreen: true }).execute({ operation: 'ui-inspect' });
  assert.equal(immersive.layoutFullScreen, true);
});

test('UI configure preserves the first baseline across matrix cells and restores the font', async () => {
  const h = harness();
  const first = await h.execute({ operation: 'ui-configure', fontScale: 1.3, widthVp: 320 });
  assert.equal(first.widthVp, 320); assert.equal(first.fontScale, 1.3);
  await h.execute({ operation: 'ui-configure', fontScale: 2, widthVp: 840 });
  assert.equal(JSON.parse(h.files.get('/cache/ui-window-original.json')).fontScale, 1);
  await h.execute({ operation: 'ui-restore' });
  assert.equal(h.config.fontSizeScale, 1); assert.equal(h.files.size, 0);
});

test('UI configure records refused window sizes instead of claiming requested geometry', async () => {
  const h = harness({ denied: true });
  const actual = await h.execute({ operation: 'ui-configure', fontScale: 2, widthVp: 320 });
  assert.equal(actual.widthVp, 480); assert.match(actual.resizeError, /unsupported/);
  await h.execute({ operation: 'ui-restore' }); assert.equal(h.config.fontSizeScale, 1);
});

test('UI test controls reject other foreground abilities and invalid matrix inputs', async () => {
  const other = harness({ top: 'OtherAbility' });
  await assert.rejects(other.execute({ operation: 'ui-configure', fontScale: 2 }), /foreground/);
  assert.equal(other.files.size, 0);
  const h = harness();
  for (const fields of [{ fontScale: 3 }, { fontScale: 1, widthVp: NaN }, { fontScale: 1, heightVp: -1 }]) {
    await assert.rejects(h.execute({ operation: 'ui-configure', ...fields }), /finite/);
  }
  assert.equal(h.files.size, 0); assert.equal(h.config.fontSizeScale, 1);
});

test('UI direct routes are limited to owned QA fixtures and existing media pages', async () => {
  const h = harness();
  await assert.rejects(h.execute({ operation: 'ui-open', page: 'pages/ImageEditor', assetId: 'user-id' }), /owned/);
  await assert.rejects(h.execute({ operation: 'ui-open', page: '../other', assetId: 'perfqa-run-ui-1' }), /owned/);
  await h.execute({ operation: 'ui-open', page: 'pages/Viewer', assetId: 'perfqa-run-ui-1', ids: ['perfqa-run-ui-2'] });
  assert.equal(h.requests.length, 1); assert.equal(h.requests[0].params.id, 'perfqa-run-ui-1');
});

test('legacy raw UI route JSON can omit the optional font scale', async () => {
  const h = harness();
  await h.executeRaw('{"operation":"ui-open","page":"pages/Viewer","assetId":"perfqa-run-ui-1","ids":[]}');
  assert.equal(h.requests.length, 1);
  assert.equal(h.config.fontSizeScale, 1); assert.equal(h.files.size, 0);
});

test('UI owned route can apply and restore a font in the same startup command', async () => {
  const h = harness();
  await assert.rejects(h.execute({ operation: 'ui-open', page: 'pages/ImageEditor',
    assetId: 'perfqa-run-ui-1', fontScale: 3 }), /fontScale/);
  await assert.rejects(h.execute({ operation: 'ui-open', page: 'pages/ImageEditor',
    assetId: 'user-id', fontScale: 2 }), /owned/);
  assert.equal(h.files.size, 0); assert.equal(h.config.fontSizeScale, 1);
  const opened = await h.execute({ operation: 'ui-open', page: 'pages/ImageEditor',
    assetId: 'perfqa-run-ui-1', fontScale: 2 });
  assert.equal(opened.fontScale, 2); assert.equal(opened.requestedFontScale, 2);
  assert.equal(h.requests.length, 1);
  assert.equal(JSON.parse(h.files.get('/cache/ui-window-original.json')).fontScale, 1);
  await h.execute({ operation: 'ui-open', page: 'pages/Viewer', assetId: 'perfqa-run-ui-1', fontScale: 1.3 });
  assert.equal(JSON.parse(h.files.get('/cache/ui-window-original.json')).fontScale, 1);
  await h.execute({ operation: 'ui-restore' });
  assert.equal(h.config.fontSizeScale, 1); assert.equal(h.files.size, 0);
});

for (const initialStatus of [1, 2, 3]) test('UI restores original window mode ' + initialStatus, async () => {
  const h = harness({ initialStatus });
  const configured = await h.execute({ operation: 'ui-configure', fontScale: 2, widthVp: 600 });
  assert.equal(configured.widthVp, 600); assert.equal(configured.resizeError, '');
  const restored = await h.execute({ operation: 'ui-restore' });
  assert.equal(restored.status, initialStatus); assert.equal(restored.fontScale, 1);
  assert.equal(h.files.size, 0);
});

test('UI rejects resizing split screen before changing font, window or snapshot', async () => {
  const h = harness({ initialStatus: 5 });
  await assert.rejects(h.execute({ operation: 'ui-configure', fontScale: 2, widthVp: 600 }), /cannot be restored/);
  assert.equal(h.config.fontSizeScale, 1); assert.equal(h.files.size, 0);
});
