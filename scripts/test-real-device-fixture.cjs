#!/usr/bin/env node
const assert = require('node:assert/strict');
const path = require('node:path');
const { test } = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');
const source = path.resolve(__dirname, '../entry/src/ohosTest/ets/util');
const { QaRealFixturePlan: plan } = loader()(path.join(source, 'RealFixturePlan.ets'));
const folder = '/app/perfqa-run1';
const original = () => ({ id: 'user1', path: '/app/images/user.jpg', name: 'original', favorite: true });
const fixture = () => ({ id: 'perfqa-run1-static-1', path: folder + '/1.png' });

test('real fixture append and cleanup preserve current user objects and concurrent new records', () => {
  const user = original(), qa = fixture();
  const merged = plan.merge([user], [qa], 'run1', folder);
  assert.deepEqual(merged, [qa, user]); assert.equal(merged[1], user);
  user.name = 'renamed while testing';
  const later = { id: 'later-user-record', path: '/app/images/later.jpg' };
  const cleaned = plan.remove([qa, user, later], [qa.id], 'run1', folder);
  assert.deepEqual(cleaned, [user, later]);
  assert.equal(cleaned[0], user); assert.equal(cleaned[0].name, 'renamed while testing');
});

test('fixture scope rejects path traversal, duplicate and pre-existing IDs', () => {
  assert.throws(() => plan.prefix('../run'), /Invalid/);
  assert.throws(() => plan.merge([fixture()], [fixture()], 'run1', folder), /Existing/);
  assert.throws(() => plan.merge([original(), original()], [fixture()], 'run1', folder), /duplicate/);
  assert.throws(() => plan.merge([original()], [{ id: 'user1', path: folder + '/1.png' }], 'run1', folder), /ownership/);
});

test('cleanup refuses unknown QA records and changed paths but tolerates already removed QA', () => {
  const qa = fixture();
  assert.throws(() => plan.remove([{ ...qa, path: '/app/images/user.jpg' }], [qa.id], 'run1', folder), /path changed/);
  assert.throws(() => plan.remove([{ id: 'perfqa-run1-unknown', path: folder + '/x' }], [qa.id], 'run1', folder), /Unexpected/);
  assert.throws(() => plan.remove([original()], ['user1'], 'run1', folder), /manifest/);
  assert.throws(() => plan.remove([qa], [qa.id, qa.id], 'run1', folder), /manifest/);
  const user = original(); assert.deepEqual(plan.remove([user], [qa.id], 'run1', folder), [user]);
});

test('fixture resolver selects only an existing production file and never fabricates state', () => {
  const checked = [];
  const { QaFixtureFiles } = loader({ '@kit.CoreFileKit': { fileIo: { statSync: file => {
    checked.push(file);
    if (file !== '/app/haps/entry/files/download-state.json') throw new Error('missing');
    return { isFile: () => true };
  } } } })(path.join(source, 'FixtureFiles.ets'));
  assert.equal(QaFixtureFiles.stateRoot('/app/files', '/common/files'), '/app/haps/entry/files');
  assert.deepEqual(checked, ['/app/haps/entry/files/download-state.json']);
});

for (const profile of ['performance', 'ui']) test('actual '+profile+' prepare rereads latest records/settings and cleanup preserves them', async () => {
  const sourceRoot = path.resolve(__dirname, '../entry/src/main/ets');
  const ets = name => path.join(sourceRoot, name + '.ets');
  const loadPure = loader();
  const { SavedState, DownloadItem } = loadPure(ets('model/Models'));
  const { StoreState } = loadPure(ets('service/StoreState'));
  const make = id => { const item = new DownloadItem(); item.id = id; item.status = 'completed'; item.path = '/original/' + id;
    item.name = id; item.url = 'https://user.invalid/' + id; return item; };
  const initial = new SavedState(); initial.downloads = [make('original')];
  const statePath = '/app/haps/entry/files/download-state.json';
  const memory = new Map([[statePath, StoreState.serialize(initial)]]), directories = new Set();
  const descriptors = new Map(); let serial = 0, injected = false, run;
  const parameters = { '-s realFixture': 'prepare', '-s qaRun': 'run1', '-s qaExpectedIds': 'original' };
  if (profile === 'ui') parameters['-s qaProfile'] = 'ui';
  const context = { filesDir: '/app/files', resourceManager: { getRawFileContentSync: () => new Uint8Array([1, 2, 3]) } };
  const native = { OpenMode: { CREATE: 1, WRITE_ONLY: 2, TRUNC: 4 },
    accessSync: file => memory.has(file) || directories.has(file),
    statSync: file => { if (!memory.has(file)) throw new Error('missing'); return { isFile: () => true }; },
    readTextSync: file => { if (!memory.has(file)) throw new Error('missing'); return memory.get(file); },
    mkdirSync: file => directories.add(file),
    openSync: file => {
      if (!injected && (file.endsWith('PerfQA-static-0032.png') || file.endsWith('PerfQA-UI-02-long.png'))) {
        const concurrent = StoreState.normalized(StoreState.parse(memory.get(statePath)));
        concurrent.downloads[0].name = 'renamed during async IO'; concurrent.downloads.push(make('new-user-record'));
        concurrent.themeMode = 'dark'; concurrent.galleryAutoplay = false;
        memory.set(statePath, StoreState.serialize(concurrent)); injected = true;
      }
      descriptors.set(++serial, file); return { fd: serial };
    }, writeSync: (fd, buffer) => { memory.set(descriptors.get(fd), new Uint8Array(buffer)); return buffer.byteLength; },
    closeSync: () => {}, listFileSync: folder => [...memory.keys()].filter(p => p.startsWith(folder + '/')).map(p => p.slice(folder.length + 1)),
    unlinkSync: file => { if (!memory.delete(file)) throw new Error('missing'); }, rmdirSync: file => directories.delete(file) };
  const module = loader({ '@kit.CoreFileKit': { fileIo: native },
    '@kit.AbilityKit': { application: { createModuleContext: async (_context, name) => {
      assert.ok(['entry', 'entry_test'].includes(name));
      return context;
    } } },
    '@ohos/hypium': { describe: (_name, body) => body(), it: (_name, _flags, body) => { run = body; },
      expect: actual => ({ assertEqual: expected => assert.equal(actual, expected), assertTrue: () => assert.equal(actual, true) }) },
    '@kit.TestKit': { abilityDelegatorRegistry: {
      getArguments: () => ({ parameters }), getAbilityDelegator: () => ({ print: async () => {}, getAppContext: () => ({ getApplicationContext: () => context }) }) } },
    [ets('service/StatePersistence')]: { StatePersistence: class { save(file, text) { memory.set(file, text); return true; } } }
  })(path.resolve(__dirname, '../entry/src/ohosTest/ets/test/RealDeviceFixture.test.ets'));
  module.default(); await run();
  let current = StoreState.normalized(StoreState.parse(memory.get(statePath)));
  assert.equal(injected, true); assert.equal(current.downloads.length, profile === 'ui' ? 8 : 1022);
  assert.equal(current.downloads.find(x => x.id === 'original').name, 'renamed during async IO');
  assert.equal(current.themeMode, 'dark'); assert.equal(current.galleryAutoplay, false);
  parameters['-s realFixture'] = 'cleanup'; await run();
  current = StoreState.normalized(StoreState.parse(memory.get(statePath)));
  assert.deepEqual(current.downloads.map(x => x.id), ['original', 'new-user-record']);
  assert.equal(current.downloads[0].name, 'renamed during async IO');
  assert.equal(current.themeMode, 'dark'); assert.equal(current.galleryAutoplay, false);
  assert.equal(directories.size, 0); assert.deepEqual([...memory.keys()], [statePath]);
  parameters['-s realFixture'] = 'prepare'; parameters['-s qaExpectedIds'] = 'wrong-namespace-id';
  await assert.rejects(run, /verified baseline/);
  assert.equal(directories.size, 0); assert.deepEqual([...memory.keys()], [statePath]);
});

test('strict real-device root refuses a common legacy state even when that file exists', () => {
  const checked = [];
  const { QaFixtureFiles } = loader({ '@kit.CoreFileKit': { fileIo: { statSync: file => {
    checked.push(file);
    if (file !== '/app/files/download-state.json') throw new Error('missing');
    return { isFile: () => true };
  } } } })(path.join(source, 'FixtureFiles.ets'));
  assert.throws(() => QaFixtureFiles.stateRoot('/app/files', '/app/files', true), /Production state not found/);
  assert.deepEqual(checked, ['/app/haps/entry/files/download-state.json']);
});

test('UI fixture profile reuses six packaged media oracles with distinct names', () => {
  const fs = require('node:fs');
  const assets = plan.uiAssets();
  assert.equal(assets.length, 6);
  assert.equal(new Set(assets.map(a => a.name)).size, 6);
  for (const asset of assets) assert.ok(fs.existsSync(path.resolve(__dirname, '../entry/src/ohosTest/resources/rawfile', asset.raw)));
  assert.equal(assets.filter(a => a.animated).length, 1);
  assert.equal(assets.filter(a => a.kind === 'livephoto').length, 1);
  assert.ok(assets.some(a => a.height / a.width > 4));
});
