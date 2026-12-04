const assert = require('node:assert/strict');
const path = require('node:path');
const { test } = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');
const source = path.resolve(__dirname, '../entry/src/main/ets');
const ets = name => path.join(source, name + '.ets');

// Run real admission, receipt persistence, ZIP packing orchestration and delivery;
// replace only native files, compression, album dialogs and unrelated device services.
function destinationHarness() {
  const copies = [], dialogs = [], files = new Set();
  let copyOk = true;
  const load = loader({
    '@kit.BasicServicesKit': { request: {}, zlib: {
      CompressLevel: { COMPRESS_LEVEL_DEFAULT_COMPRESSION: 1 },
      compressFiles: async (_paths, target) => files.add(target)
    } },
    '@kit.CoreFileKit': { fileIo: {
      accessSync: p => files.has(p), mkdirSync: () => {},
      statSync: () => ({ size: 10 }),
      renameSync: (a, b) => { files.delete(a); files.add(b); },
      unlinkSync: p => files.delete(p)
    } },
    '@kit.ArkWeb': { webview: {} }, '@kit.ArkTS': { util: {} }, '@kit.ImageKit': { image: {} },
    [ets('service/FileActions')]: {
      copyIntoDirectory: async (file, folder) => { copies.push([file, folder]); return { ok: copyOk, message: 'fixture' }; },
      saveImagesToGallery: async (_context, paths, _names, _alive, onSaved) => {
        dialogs.push(paths); onSaved(paths, false); return { ok: true, message: '' };
      }
    },
    [ets('service/EditJournal')]: { EditJournal: {} },
    [ets('service/LibraryCatalog')]: { LIBRARY_CATALOG: {} },
    [ets('service/GripSensor')]: {}, [ets('service/AntiPeep')]: {},
    [ets('service/LivePhoto')]: {}, [ets('service/StillFrames')]: {},
    [ets('widget/WidgetForms')]: {}, [ets('widget/WidgetSnapshot')]: {}
  });
  const { DownloadStore: store } = load(ets('service/DownloadStore'));
  const { StoreState } = load(ets('service/StoreState'));
  store.context = { filesDir: '/files' }; store.notify = () => {}; store.pump = () => {};
  store.removeDirectory = () => {}; store.wireDelivery();
  const add = (zip = false, live = false, destination) => {
    store.add([{ uid: 'a', url: 'https://image/a.png', name: 'a.png', kind: live ? 'livephoto' : 'image',
      motionUrl: '', description: '', selected: true, userNamed: false }], 'https://page', 'Page', zip, true,
      'original', destination);
    const item = store.downloads[0]; files.add(item.path); return item;
  };
  const restart = () => store.adopt(StoreState.normalized(StoreState.parse(StoreState.serialize(store.snapshot()))));
  return { store, load, add, restart, copies, dialogs, files, setCopyOk: ok => { copyOk = ok; } };
}

test('one-time folder applies to image and ZIP without changing the default', () => {
  const h = destinationHarness(); const { store } = h;
  store.downloadLocation = 'gallery';
  const chosen = { location: 'custom', folderUri: 'file://docs/one-time' };
  const image = h.add(false, false, chosen);
  assert.equal(image.receipt.target, 'custom');
  assert.equal(image.receipt.folderUri, chosen.folderUri);
  image.status = 'completed';
  h.add(true, false, chosen);
  assert.equal(store.batches[0].receipt.folderUri, chosen.folderUri);
  assert.equal(store.downloads[0].receipt.folderUri, chosen.folderUri);
  assert.equal(store.downloadLocation, 'gallery');
});

test('one-time album keeps ZIP local and Live Photo on album', () => {
  const h = destinationHarness(); const { store } = h;
  store.downloadLocation = 'app';
  const chosen = { location: 'gallery', folderUri: '' };
  h.add(true, false, chosen);
  assert.equal(store.batches[0].receipt.target, 'app');
  assert.equal(store.downloads[0].receipt.target, 'app');
  h.add(true, true, chosen);
  assert.equal(store.downloads[0].receipt.target, 'gallery');
  assert.equal(store.downloadLocation, 'app');
});

for (const location of ['app', 'gallery', 'custom']) {
  test('enqueue freezes ' + location + ' before global settings change and restart', async () => {
    const h = destinationHarness(); const { store } = h;
    store.downloadLocation = location; store.customDirUri = 'file://docs/A';
    h.add();
    assert.equal(store.downloads[0].receipt.target, location);
    assert.equal(store.downloads[0].receipt.status, 'queued');
    store.downloadLocation = location === 'app' ? 'custom' : 'app';
    store.customDirUri = 'file://docs/B';
    h.restart();
    const item = store.downloads[0];
    assert.equal(item.receipt.status, 'queued', 'planned save is not an interrupted system dialog');
    store.delivery.setForeground(false);
    await store.delivery.deliver(item);
    assert.equal(item.receipt.target, location);
    assert.deepEqual(h.copies.map(c => c[1]), location === 'custom' ? ['file://docs/A'] : []);
    assert.equal(item.receipt.status, location === 'app' ? 'local' : location === 'gallery' ? 'pending' : 'saved');
    store.delivery.stop();
  });
}

test('ZIP batch target survives restart and pack uses its own receipt', async () => {
  const h = destinationHarness(); const { store } = h;
  store.downloadLocation = 'custom'; store.customDirUri = 'file://docs/A'; h.add(true);
  store.downloadLocation = 'custom'; store.customDirUri = 'file://docs/B';
  h.restart();
  const batch = store.batches[0]; const item = store.downloads[0];
  assert.equal(batch.receipt.target, 'custom');
  assert.equal(batch.receipt.folderUri, 'file://docs/A');
  assert.equal(batch.receipt.status, 'queued');
  await store.pack(batch, [item], 0);
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(store.zips.length, 1);
  assert.deepEqual(h.copies.map(c => c[1]), ['file://docs/A']);
  assert.equal(store.zips[0].receipt.status, 'saved');
});

test('ZIP configured for album remains local even after settings change to a folder', async () => {
  const h = destinationHarness(); const { store } = h;
  store.downloadLocation = 'gallery'; h.add(true);
  store.downloadLocation = 'custom'; store.customDirUri = 'file://docs/B';
  await store.pack(store.batches[0], [store.downloads[0]], 0);
  assert.equal(store.zips[0].receipt.target, 'app');
  assert.equal(store.zips[0].receipt.status, 'local');
  assert.deepEqual(h.copies, []); assert.deepEqual(h.dialogs, []);
});

test('single image retry keeps the confirmed folder while manual album save can change it', async () => {
  const h = destinationHarness(); const { store } = h;
  store.downloadLocation = 'custom'; store.customDirUri = 'file://docs/A'; const item = h.add();
  item.status = 'completed'; h.setCopyOk(false);
  await store.delivery.deliver(item);
  store.downloadLocation = 'custom'; store.customDirUri = 'file://docs/B';
  h.setCopyOk(true); store.retryDelivery(item);
  await new Promise(resolve => setImmediate(resolve));
  assert.deepEqual(h.copies.map(c => c[1]), ['file://docs/A', 'file://docs/A']);
  store.delivery.setForeground(false); store.saveToGallery(item);
  assert.equal(item.receipt.target, 'gallery'); assert.equal(item.receipt.status, 'pending');
  store.delivery.stop();
});

test('ZIP retry keeps its recorded folder after another folder becomes the default', async () => {
  const h = destinationHarness(); const { store } = h;
  store.downloadLocation = 'custom'; store.customDirUri = 'file://docs/A'; h.add(true); h.setCopyOk(false);
  await store.pack(store.batches[0], [store.downloads[0]], 0);
  await new Promise(resolve => setImmediate(resolve));
  store.downloadLocation = 'custom'; store.customDirUri = 'file://docs/B'; h.setCopyOk(true);
  store.retryArchiveDelivery(store.zips[0]); await new Promise(resolve => setImmediate(resolve));
  assert.deepEqual(h.copies.map(c => c[1]), ['file://docs/A', 'file://docs/A']);
});

test('completed downloads awaiting their first external save recover with an explicit retry', () => {
  const h = destinationHarness(); const { store } = h;
  store.downloadLocation = 'custom'; store.customDirUri = 'file://docs/A';
  const item = h.add(); item.status = 'completed';
  h.restart();
  assert.equal(store.downloads[0].receipt.status, 'interrupted');
  assert.equal(store.downloads[0].receipt.folderUri, 'file://docs/A');
  assert.deepEqual(h.copies, [], 'restore must not repeat an external write');
});

test('abandoning a failed ZIP keeps its members on the original destination', async () => {
  const h = destinationHarness(); const { store } = h;
  store.downloadLocation = 'custom'; store.customDirUri = 'file://docs/A'; const item = h.add(true);
  item.status = 'failed'; h.files.delete(item.path);
  store.batches[0].status = 'failed';
  store.downloadLocation = 'custom'; store.customDirUri = 'file://docs/B';
  store.dismissBatch(store.batches[0].id);
  assert.equal(item.batchId, ''); assert.equal(item.receipt.folderUri, 'file://docs/A');
  store.prepareRetry(item); h.files.add(item.path); item.status = 'completed';
  await store.delivery.deliver(item);
  assert.deepEqual(h.copies.map(c => c[1]), ['file://docs/A']);
});

for (const canActivate of [true, false]) {
  test('directory copy reactivates its own URI and preserves temporary grants: ' + canActivate, async () => {
    const events = [];
    const load = loader({
      '@kit.CoreFileKit': {
        fileShare: { OperationMode: { READ_MODE: 1, WRITE_MODE: 2, CREATE_MODE: 4 },
          activatePermission: async policies => {
            events.push(['activate', policies[0].uri]);
            if (!canActivate) throw new Error('no persistent grant');
          } },
        fileUri: { FileUri: class { constructor(uri) { this.path = uri.replace('file://docs', '/docs'); } } },
        fileIo: { OpenMode: { READ_ONLY: 1, READ_WRITE: 2, CREATE: 4 },
          openSync: (p, mode) => {
            if (p !== '/source' && mode === 1) throw new Error('free name');
            events.push(['open', p]); return { fd: p };
          }, closeSync: () => {}, copyFile: async () => events.push(['copy']) }
      },
      '@kit.ImageKit': {}, '@kit.MediaLibraryKit': {}, '@kit.ShareKit': {}, '@kit.ArkData': {}
    });
    const { copyIntoDirectory } = load(ets('service/FileActions'));
    const result = await copyIntoDirectory('/source', 'file://docs/A', 'photo.png');
    assert.equal(result.ok, true);
    assert.deepEqual(events[0], ['activate', 'file://docs/A']);
    assert.ok(events.some(e => e[0] === 'open' && e[1] === '/docs/A/photo.png'));
  });
}

test('new tasks use the new default while earlier tasks and Live Photos keep their plans', () => {
  const h = destinationHarness(); const { store } = h;
  store.downloadLocation = 'gallery'; const live = h.add(true, true);
  assert.equal(live.batchId, ''); assert.equal(live.receipt.target, 'gallery');
  store.downloadLocation = 'custom'; store.customDirUri = 'file://docs/B';
  const next = h.add(false);
  assert.equal(next.receipt.target, 'custom'); assert.equal(next.receipt.folderUri, 'file://docs/B');
  assert.equal(live.receipt.target, 'gallery');
});

test('legacy in-flight records without a plan capture a target once without changing old receipts', async () => {
  const h = destinationHarness(); const { store, load } = h;
  const { DownloadItem } = load(ets('model/Models'));
  const legacy = new DownloadItem(); legacy.path = '/old';
  store.downloadLocation = 'custom'; store.customDirUri = 'file://docs/A';
  await store.delivery.deliver(legacy);
  store.downloadLocation = 'custom'; store.customDirUri = 'file://docs/B';
  await store.delivery.deliver(legacy, true);
  assert.deepEqual(h.copies.map(c => c[1]), ['file://docs/A', 'file://docs/A']);
});
