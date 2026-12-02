#!/usr/bin/env node
const assert = require('node:assert/strict');
const path = require('node:path');
const { test } = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');

const source = path.resolve(__dirname, '../entry/src/main/ets');
const modulePath = (name) => path.join(source, name + '.ets');

function viewerHarness() {
  const listeners = new Set();
  const records = [];
  const existing = new Set();
  const fileChecks = [];
  const store = {
    downloads: records,
    exists: (file) => { fileChecks.push(file); return existing.has(file); },
    subscribe: (listener) => listeners.add(listener),
    unsubscribe: (listener) => listeners.delete(listener),
    renameDownload: (item, name) => { item.name = name; listeners.forEach((listener) => listener()); return true; },
    trashDownload: (item) => {
      const index = records.indexOf(item);
      if (index < 0) return false;
      records.splice(index, 1);
      listeners.forEach((listener) => listener());
      return true;
    },
    recoverMissing: (item) => {
      const active = records.some((entry) => entry !== item && entry.url === item.url && entry.kind === item.kind
        && ['queued', 'waiting', 'running', 'paused', 'starting'].includes(entry.status));
      if (item.url.length === 0 || item.origin !== 'download') return 'missing_source';
      if (active) return 'active_source';
      item.missingRecovery = true;
      item.status = 'queued';
      listeners.forEach((listener) => listener());
      return 'started';
    },
    saveToGallery: () => {}
  };
  const load = loader({
    '@kit.AbilityKit': { common: {} },
    '@kit.CoreFileKit': { fileUri: { getUriFromPath: (file) => 'file://' + file } },
    [modulePath('service/DownloadStore')]: { DownloadStore: store },
    [modulePath('service/FileActions')]: {
      exportFile: async () => ({ ok: true, message: '' }),
      shareFile: async () => ({ ok: true, message: '' }),
      shareLivePhoto: async () => ({ ok: true, message: '' })
    },
    [modulePath('theme/Tokens')]: { kindOf: () => '图片' }
  });
  const { ViewerViewModel } = load(modulePath('viewmodel/ViewerViewModel'));
  const make = (id) => ({ id, origin: 'download', url: 'https://example.test/' + id, sourcePage: '', path: '/' + id,
    stillPath: '', motionPath: '', status: 'completed', kind: 'image', animated: false,
    missingRecovery: false, size: 10, finishedAt: 1, name: id + '.jpg', note: '',
    receipt: { status: '', message: '' } });
  return { ViewerViewModel, records, existing, listeners, make, fileChecks };
}

test('viewer opens the requested image and keeps its order after store refresh', () => {
  const h = viewerHarness();
  h.records.push(h.make('a'), h.make('b'), h.make('c'));
  h.existing.add('/a'); h.existing.add('/b'); h.existing.add('/c');
  const vm = new h.ViewerViewModel();
  vm.start({ id: 'b', ids: ['a', 'b', 'c'], rename: true, transitionId: 'b',
    posterUri: 'file://thumbnail.jpg' });
  assert.equal(vm.currentId(), 'b');
  assert.equal(vm.slides[1].src, 'file:///b');
  assert.equal(vm.local, true);
  assert.equal(vm.transitionId, 'b');
  assert.equal(vm.posterId, 'b');
  assert.equal(vm.posterUri, 'file://thumbnail.jpg');
  vm.setIndex(2);
  assert.equal(vm.currentId(), 'c');
  assert.equal(vm.transitionId, 'c');
  vm.stop();
  assert.equal(h.listeners.size, 0);
});

test('viewer deletion prefers the next surviving image and closes after the last', () => {
  const h = viewerHarness();
  h.records.push(h.make('a'), h.make('b'), h.make('c'));
  const vm = new h.ViewerViewModel();
  vm.start({ id: 'b', ids: ['a', 'b', 'c'] });
  assert.equal(vm.deleteCurrent(), false);
  assert.equal(vm.currentId(), 'c');
  assert.equal(vm.deleteCurrent(), false);
  assert.equal(vm.currentId(), 'a');
  assert.equal(vm.deleteCurrent(), true);
  assert.equal(vm.missing, true);
  vm.stop();
});

test('viewer distinguishes a missing local file from an unfinished download', () => {
  const h = viewerHarness();
  const item = h.make('a');
  h.records.push(item);
  const vm = new h.ViewerViewModel();
  vm.start({ id: 'a' });
  assert.match(vm.localHint(), /应用内文件已不存在/);
  item.status = 'running';
  vm.refresh();
  assert.match(vm.localHint(), /还没下载完成/);
  vm.stop();
});

test('viewer offers recovery only for a missing downloadable original', () => {
  const h = viewerHarness();
  const item = h.make('a');
  h.records.push(item);
  const vm = new h.ViewerViewModel();
  vm.start({ id: 'a' });
  assert.equal(vm.missingOriginal(), true);
  assert.equal(vm.canRecoverMissing(), true);
  assert.equal(vm.recoverCurrent(), 'started');
  assert.equal(vm.recoveringMissing(), true);
  assert.match(vm.localHint(), /重新下载中/);
  vm.stop();
});

test('viewer keeps delete-only recovery for local records without a source URL', () => {
  const h = viewerHarness();
  const item = h.make('local');
  item.origin = 'edited';
  item.url = '';
  h.records.push(item);
  const vm = new h.ViewerViewModel();
  vm.start({ id: 'local' });
  assert.equal(vm.missingOriginal(), true);
  assert.equal(vm.canRecoverMissing(), false);
  assert.equal(vm.recoverCurrent(), 'missing_source');
  vm.stop();
});

test('viewer refuses missing-file recovery while the same source is active', () => {
  const h = viewerHarness();
  const missing = h.make('missing');
  const active = h.make('active');
  active.url = missing.url;
  active.status = 'running';
  h.records.push(missing, active);
  const vm = new h.ViewerViewModel();
  vm.start({ id: 'missing', ids: ['missing', 'active'] });
  assert.equal(vm.recoverCurrent(), 'active_source');
  assert.equal(missing.status, 'completed');
  vm.stop();
});

test('viewer invalidates cached local sources when files disappear or return', () => {
  const h = viewerHarness();
  const item = h.make('a');
  h.records.push(item); h.existing.add('/a');
  const vm = new h.ViewerViewModel(); vm.start({ id: 'a' });
  const initial = vm.slides;
  item.processed = 5; vm.refresh();
  assert.equal(vm.slides, initial, 'progress keeps stable slides');
  h.existing.delete('/a'); vm.refresh();
  assert.equal(vm.local, false);
  assert.equal(vm.slides[0].downloaded, false);
  assert.equal(vm.slides[0].src, item.url);
  assert.equal(vm.slides[0].localPath, '');
  assert.equal(vm.missingOriginal(), true);
  h.existing.add('/a'); vm.refresh();
  assert.equal(vm.local, true);
  assert.equal(vm.slides[0].downloaded, true);
  assert.equal(vm.slides[0].src, 'file:///a');
  vm.stop();
});

test('viewer progress notifications reuse files while explicit refresh checks external changes', () => {
  const h = viewerHarness(); const a = h.make('a'), b = h.make('b');
  h.records.push(a, b); h.existing.add('/a'); h.existing.add('/b');
  const vm = new h.ViewerViewModel(); vm.start({ id: 'a', ids: ['a', 'b'] });
  h.fileChecks.length = 0; a.processed = 8;
  h.listeners.forEach(listener => listener());
  assert.deepEqual(h.fileChecks, [], 'progress must not scan the gallery');
  b.path = '/renamed'; h.listeners.forEach(listener => listener());
  assert.deepEqual(h.fileChecks, ['/renamed'], 'only changed paths are rechecked');
  assert.equal(vm.slides[1].downloaded, false);
  h.fileChecks.length = 0; vm.setIndex(1);
  assert.deepEqual(h.fileChecks, ['/renamed'], 'swiping rechecks only the selected image');
  h.existing.delete('/a'); vm.setIndex(0);
  assert.equal(vm.local, false); assert.equal(vm.slides[0].src, a.url);
  vm.stop();
});

test('viewer refreshes live-photo components independently of the archive record', () => {
  const h = viewerHarness(); const item = h.make('live');
  Object.assign(item, { kind: 'livephoto', stillPath: '/still', motionPath: '/motion' });
  h.records.push(item); ['/live', '/still', '/motion'].forEach(p => h.existing.add(p));
  const vm = new h.ViewerViewModel(); vm.start({ id: 'live' });
  h.existing.delete('/motion'); vm.refresh();
  assert.equal(vm.slides[0].motionPath, '');
  assert.equal(vm.slides[0].stillPath, '/still');
  h.existing.delete('/still'); vm.refresh();
  assert.equal(vm.slides[0].stillPath, '');
  assert.equal(vm.slides[0].localPath, '');
  h.existing.add('/still'); h.existing.add('/motion'); vm.refresh();
  assert.equal(vm.slides[0].src, 'file:///still');
  assert.equal(vm.slides[0].motionPath, '/motion'); vm.stop();
});

test('preview tools ignore metadata from a previously selected image', async () => {
  const pending = new Map();
  const listeners = new Set();
  class ImageMetadata { constructor() { this.width = 0; this.height = 0; } }
  const load = loader({
    [modulePath('model/LibraryAsset')]: { AnalysisToken: class { cancel() {} } },
    [modulePath('service/DownloadStore')]: { DownloadStore: {
      downloads: [], exists: () => false, subscribe: () => {}, unsubscribe: () => {}
    } },
    [modulePath('service/ImageTools')]: { ImageMetadata, ImageTools: {
      metadata: (file) => new Promise((resolve) => pending.set(file, resolve)),
      copy: async () => {}, link: () => '', open: async () => {}
    } },
    [modulePath('service/ImageSuperResolution')]: { ImageSuperResolution: {
      available: () => false, unavailableHint: () => '不可用'
    } },
    [modulePath('service/LibraryCatalog')]: { LIBRARY_CATALOG: {
      subscribe: (listener) => listeners.add(listener),
      unsubscribe: (listener) => listeners.delete(listener),
      getMeta: () => ({ favorite: false, tags: [], albumIds: [] }), userAlbums: () => []
    } },
    [modulePath('service/LibraryAnalysis')]: { LibraryAnalysis: {} },
    [modulePath('service/MediaFormat')]: { MediaFormat: { isLivepicStill: () => false } }
  });
  const { PreviewToolsViewModel } = load(modulePath('viewmodel/PreviewToolsViewModel'));
  const vm = new PreviewToolsViewModel();
  vm.start({ id: 'first', localPath: '/first', libraryId: '', width: 0, height: 0 });
  vm.load({ id: 'second', localPath: '/second', libraryId: '', width: 0, height: 0 });
  pending.get('/first')({ width: 100, height: 100 });
  await Promise.resolve();
  assert.equal(vm.metadata.width, 0);
  pending.get('/second')({ width: 200, height: 300 });
  await Promise.resolve();
  assert.equal(vm.dimensions(), '200 × 300');
  vm.stop();
  assert.equal(listeners.size, 0);
});

test('preview tools cancel library OCR when the selected image changes', async () => {
  let finish;
  let activeToken;
  class AnalysisToken {
    constructor() { this.cancelled = false; }
    cancel() { this.cancelled = true; }
  }
  class ImageMetadata { constructor() { this.width = 0; this.height = 0; } }
  const downloads = [{ id: 'first', status: 'completed', path: '/first' }];
  const load = loader({
    [modulePath('model/LibraryAsset')]: { AnalysisToken },
    [modulePath('service/DownloadStore')]: { DownloadStore: {
      downloads, subscribe: () => {}, unsubscribe: () => {}
    } },
    [modulePath('service/ImageTools')]: { ImageMetadata, ImageTools: {
      metadata: async () => new ImageMetadata()
    } },
    [modulePath('service/ImageSuperResolution')]: { ImageSuperResolution: {} },
    [modulePath('service/LibraryCatalog')]: { LIBRARY_CATALOG: {
      subscribe: () => {}, unsubscribe: () => {}, getMeta: () => ({ favorite: false, tags: [], albumIds: [] }),
      userAlbums: () => [],
      getIndex: () => undefined
    } },
    [modulePath('service/LibraryAnalysis')]: { LibraryAnalysis: {
      ocr: (_items, _force, token) => {
        activeToken = token;
        return new Promise((resolve) => { finish = resolve; });
      }
    } },
    [modulePath('service/MediaFormat')]: { MediaFormat: {} }
  });
  const { PreviewToolsViewModel } = load(modulePath('viewmodel/PreviewToolsViewModel'));
  const vm = new PreviewToolsViewModel();
  vm.start({ id: 'first', localPath: '/first', libraryId: 'first' });
  const recognition = vm.recognize(true);
  assert.equal(activeToken.cancelled, false);
  vm.load({ id: 'second', localPath: '/second', libraryId: '' });
  assert.equal(activeToken.cancelled, true);
  finish();
  await recognition;
  assert.equal(vm.busy, false);
  assert.equal(vm.recognizedText, '');
  vm.stop();
});

test('comparison pane discards a late response after the source changes', async () => {
  const pending = new Map();
  class AuthenticatedPreview {
    cancel() {}
    load(url) { return new Promise((resolve) => pending.set(url, resolve)); }
  }
  const load = loader({
    [modulePath('service/AuthenticatedPreview')]: { AuthenticatedPreview },
    [modulePath('service/DownloadStore')]: { DownloadStore: { context: { cacheDir: '/cache' } } },
    [modulePath('service/ImageTools')]: { ImageTools: { link: (url) => url } }
  });
  const { ComparisonPaneViewModel } = load(modulePath('viewmodel/ComparisonPaneViewModel'));
  const vm = new ComparisonPaneViewModel();
  vm.start({ id: 'first', localPath: '', url: 'https://first', sourcePage: '' });
  vm.load({ id: 'second', localPath: '', url: 'https://second', sourcePage: '' });
  pending.get('https://first')({ path: '/first', uri: 'file:///first', message: '' });
  await Promise.resolve();
  assert.equal(vm.uriValue, '');
  pending.get('https://second')({ path: '/second', uri: 'file:///second', message: '' });
  await Promise.resolve();
  assert.equal(vm.uriValue, 'file:///second');
  vm.stop();
});

test('frame save keeps the selected frame and ignores completion after reset', async () => {
  const saved = [];
  let finish;
  const load = loader({
    [modulePath('service/DownloadStore')]: { DownloadStore: { context: {} } },
    [modulePath('service/ImageTools')]: { ImageTools: { saveFrame: async (_context, file, name, index, destination) => {
      saved.push({ file, name, index, destination });
      return await new Promise((resolve) => { finish = resolve; });
    } } },
    [modulePath('service/FileActions')]: {}
  });
  const { FrameSaveViewModel } = load(modulePath('viewmodel/FrameSaveViewModel'));
  const vm = new FrameSaveViewModel();
  vm.start();
  const saving = vm.save('/animation.gif', 'animation.gif', 3, async () => 'album');
  await Promise.resolve();
  assert.deepEqual(saved, [{ file: '/animation.gif', name: 'animation.gif', index: 3, destination: 'album' }]);
  assert.equal(vm.exporting, true);
  vm.reset();
  finish({ ok: true, message: '已保存' });
  await saving;
  assert.equal(vm.notice, '');
  assert.equal(vm.exporting, false);
  vm.stop();
});

test('1000-image viewer ignores progress scans and checks only the newly selected file', () => {
  const h = viewerHarness();
  for (let i = 0; i < 1000; i++) { h.records.push(h.make(String(i))); h.existing.add('/' + i); }
  const vm = new h.ViewerViewModel(); vm.start({ id: '0', ids: h.records.map(x => x.id) });
  const slides = vm.slides; h.fileChecks.length = 0;
  h.records[Symbol.iterator] = () => { throw new Error('progress/page change traversed all records'); };
  for (let i = 0; i < 100; i++) h.listeners.forEach(fn => fn('progress'));
  vm.setIndex(500);
  assert.equal(vm.slides, slides);
  assert.equal(vm.currentId(), '500');
  assert.deepEqual(h.fileChecks, ['/500']);
  h.existing.delete('/501'); vm.setIndex(501);
  assert.equal(vm.missingOriginal(), true);
  assert.equal(vm.slides[501].downloaded, false);
  delete h.records[Symbol.iterator]; vm.stop();
});
