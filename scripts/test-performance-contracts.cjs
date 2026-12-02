#!/usr/bin/env node
const assert = require('node:assert/strict');
const path = require('node:path');
const { test } = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');
const source = path.resolve(__dirname, '../entry/src/main/ets');
const ets = name => path.join(source, name + '.ets');
const tick = () => new Promise(resolve => setImmediate(resolve));

function persistenceHarness(options = {}) {
  const files = new Map([['/state', 'previous']]);
  const fds = new Map(); let serial = 0;
  const writes = []; const reports = [];
  const open = p => { files.set(p, ''); fds.set(++serial, p); return { fd: serial }; };
  const write = (fd, buffer) => {
    const text = Buffer.from(buffer).toString(); writes.push(text);
    if (options.writeError) throw new Error('disk full');
    files.set(fds.get(fd), text);
    return options.shortWrite ? buffer.byteLength - 1 : buffer.byteLength;
  };
  const native = { OpenMode: { CREATE: 1, WRITE_ONLY: 2, TRUNC: 4 },
    openSync: open, writeSync: write, closeSync: () => {},
    open: async p => open(p), close: async () => {},
    write: async (fd, buffer) => { if (options.wait) await options.wait(); return write(fd, buffer); },
    renameSync: (a, b) => {
      if (options.renameError) throw new Error('rename failed');
      files.set(b, files.get(a)); files.delete(a);
    }, unlinkSync: p => files.delete(p) };
  const { StatePersistence } = loader({ '@kit.CoreFileKit': { fileIo: native },
    '@kit.ArkTS': { util: { TextEncoder: class { encodeInto(text) { return new TextEncoder().encode(text); } } } }
  })(ets('service/StatePersistence'));
  const writer = new StatePersistence();
  return { writer, files, writes, reports, report: ok => reports.push(ok) };
}

test('a late progress snapshot cannot replace a newer critical commit', async () => {
  let resume; const h = persistenceHarness({ wait: () => new Promise(resolve => { resume = resolve; }) });
  h.writer.progress('/state', 'old progress', h.report); await tick();
  assert.equal(h.writer.save('/state', 'committed deletion'), true);
  resume(); await tick();
  assert.equal(h.files.get('/state'), 'committed deletion');
  assert.deepEqual(h.reports, []);
  assert.deepEqual([...h.files.keys()], ['/state']);
});

test('slow progress IO coalesces queued snapshots and reports only the latest', async () => {
  let resume; let first = true;
  const h = persistenceHarness({ wait: () => first ? (first = false, new Promise(resolve => { resume = resolve; })) : undefined });
  h.writer.progress('/state', 'one', h.report); await tick();
  h.writer.progress('/state', 'two', h.report);
  h.writer.progress('/state', 'three', h.report);
  resume(); await tick();
  assert.deepEqual(h.writes, ['one', 'three']);
  assert.equal(h.files.get('/state'), 'three');
  assert.deepEqual(h.reports, [true]);
});

for (const failure of ['shortWrite', 'writeError', 'renameError']) {
  test('atomic synchronous save preserves the old state on ' + failure, () => {
    const h = persistenceHarness({ [failure]: true });
    assert.equal(h.writer.save('/state', 'new'), false);
    assert.equal(h.files.get('/state'), 'previous');
    assert.deepEqual([...h.files.keys()], ['/state']);
  });
}

test('asynchronous save failure preserves old state and reports failure', async () => {
  const h = persistenceHarness({ shortWrite: true });
  h.writer.progress('/state', 'bad', h.report); await tick();
  assert.equal(h.files.get('/state'), 'previous');
  assert.deepEqual(h.reports, [false]);
  assert.deepEqual([...h.files.keys()], ['/state']);
});

function frameHarness(options = {}) {
  const frames = []; let decodes = 0;
  const { StillFrames } = loader({ '@kit.CoreFileKit': { fileIo: {} },
    '@kit.ImageKit': { image: { createImageSource: () => ({
      getImageInfo: async () => {
        if (options.infoFailure) throw new Error('metadata failure');
        return { size: { width: 512, height: 512 } };
      },
      createPixelMap: async () => {
        decodes++;
        if (options.decodeFailure) throw new Error('decode failure');
        if (options.wait) await options.wait();
        const frame = { released: 0, getPixelBytesNumber: () => 1024 * 1024,
          release() { this.released++; } };
        frames.push(frame); return frame;
      }, release: async () => {} }) } }
  })(ets('service/StillFrames'));
  return { cache: StillFrames, frames, decodes: () => decodes };
}

test('frame cache evicts by decoded bytes before the count limit and keeps recent frames', async () => {
  const h = frameHarness();
  for (let i = 0; i < 16; i++) await h.cache.stillFrame(String(i));
  h.cache.cachedFrame('0'); // recently used, so 1 should be evicted
  await h.cache.stillFrame('16');
  assert.equal(h.cache.cachedFrame('1'), undefined);
  assert.ok(h.cache.cachedFrame('0'));
  assert.equal(h.frames[1].released, 1);
  h.cache.clear(); assert.ok(h.frames.every(x => x.released === 1));
});

test('visible frames stay valid over budget and are trimmed after release', async () => {
  const h = frameHarness();
  for (let i = 0; i < 20; i++) { h.cache.retain(String(i)); await h.cache.stillFrame(String(i)); }
  assert.ok(h.frames.every(x => x.released === 0));
  h.cache.release('0'); assert.equal(h.frames[0].released, 1);
  h.cache.clear(); assert.equal(h.frames[1].released, 0);
  for (let i = 1; i < 20; i++) h.cache.release(String(i));
  assert.ok(h.frames.every(x => x.released === 1));
});

test('concurrent frame consumers share one decoder and clear rejects late output', async () => {
  let resume;
  const h = frameHarness({ wait: () => new Promise(resolve => { resume = resolve; }) });
  const first = h.cache.stillFrame('/a'); const second = h.cache.stillFrame('/a');
  await tick(); assert.equal(h.decodes(), 1);
  h.cache.clear(); resume();
  assert.equal(await first, undefined); assert.equal(await second, undefined);
  assert.equal(h.frames[0].released, 1);
  assert.equal(h.cache.cachedFrame('/a'), undefined);
});

test('forget invalidates pending work without resurrecting a deleted image', async () => {
  let resume;
  const h = frameHarness({ wait: () => new Promise(resolve => { resume = resolve; }) });
  const pending = h.cache.stillFrame('/deleted'); await tick();
  h.cache.forget('/deleted'); resume();
  assert.equal(await pending, undefined);
  assert.equal(h.cache.cachedFrame('/deleted'), undefined);
});

test('progress across 100 tasks keeps task rows, filters and history stable', () => {
  const store = { downloads: [], batches: [], zips: [], collections: [], concurrency: 3 };
  const nativeLoad = loader({
    '@kit.CoreFileKit': { fileUri: { getUriFromPath: p => p } },
    [ets('service/DownloadStore')]: { DownloadStore: store },
    [ets('service/UiPort')]: { UiPort: class {} },
    [ets('service/FloatDownload')]: { FloatDownload: {}, FLOAT_DOWNLOAD_STATE: {} },
    [ets('theme/Metrics')]: { ScreenMetrics: {} },
    [ets('theme/Tokens')]: { formatBytes: bytes => bytes + ' B' }
  });
  const { DownloadItem } = nativeLoad(ets('model/Models'));
  for (let i = 0; i < 100; i++) {
    const item = new DownloadItem(); item.id = String(i); item.name = i + '.jpg';
    item.status = i < 3 ? 'running' : 'completed'; item.processed = 0; item.total = 100;
    store.downloads.push(item);
  }
  const { TasksViewModel } = nativeLoad(ets('viewmodel/TasksViewModel'));
  const vm = new TasksViewModel(); vm.sync();
  const active = vm.active, settled = vm.settled, counts = vm.statusCounts, options = vm.collectionOptions;
  const events = [];
  vm.rows.registerDataChangeListener({ onDataReloaded: () => events.push('reload'), onDataChange: () => events.push('change') });
  store.downloads[0].processed = 80;
  Object.defineProperty(store, 'downloads', { get() { throw new Error('progress scanned history'); } });
  vm.syncProgress();
  assert.match(vm.queueSummary, /正在接收 80 B \/ 300 B/);
  assert.equal(vm.active, active); assert.equal(vm.settled, settled);
  assert.equal(vm.statusCounts, counts); assert.equal(vm.collectionOptions, options);
  assert.deepEqual(events, []);
});

test('failed snapshot invalidation prevents an older async save from clearing its error', async () => {
  let resume;
  const h = persistenceHarness({ wait: () => new Promise(resolve => { resume = resolve; }) });
  h.writer.progress('/state', 'older snapshot', h.report); await tick();
  // Store invalidates before serializing a newer snapshot, even if serialization then throws.
  h.writer.invalidate(); resume(); await tick();
  assert.equal(h.files.get('/state'), 'previous');
  assert.deepEqual(h.reports, []);
  assert.deepEqual([...h.files.keys()], ['/state']);
});

test('1000-image admission indexes download sources once rather than scanning history per image', () => {
  const { DownloadAdmission } = loader()(ets('service/DownloadAdmission'));
  let probes = 0;
  const downloads = Array.from({ length: 1000 }, (_, i) => ({ kind: 'image', origin: 'download',
    status: 'queued', get url() { probes++; return 'https://fixture.invalid/' + i; } }));
  const pictures = Array.from({ length: 1000 }, (_, i) => ({ selected: true, kind: 'image',
    url: 'https://fixture.invalid/' + i }));
  const plan = DownloadAdmission.plan(pictures, downloads, () => false);
  assert.equal(plan.result.skippedActive, 1000);
  assert.ok(probes <= 3000, 'source probes should scale linearly; got ' + probes);
});

test('first-frame decode bursts are bounded and offscreen queued work never decodes', async () => {
  const resumes=[];
  const h=frameHarness({ wait: () => new Promise(resolve=>resumes.push(resolve)) });
  const pending=[];
  for(let i=0;i<12;i++){ h.cache.retain(String(i)); pending.push(h.cache.stillFrame(String(i))); }
  await tick(); assert.equal(h.decodes(),2);
  for(let i=0;i<12;i++) h.cache.release(String(i));
  resumes.splice(0).forEach(resume=>resume());
  assert.ok((await Promise.all(pending)).every(frame=>frame===undefined));
  assert.equal(h.decodes(),2); assert.ok(h.frames.every(frame=>frame.released===1));
  const next=h.cache.stillFrame('/next'); await tick(); assert.equal(h.decodes(),3);
  resumes.shift()(); assert.ok(await next); h.cache.clear();
});

test('clearing a saturated first-frame queue does not block new work or resurrect stale frames', async () => {
  const resumes=[];
  const h=frameHarness({wait:()=>new Promise(resolve=>resumes.push(resolve))});
  const old=Array.from({length:8},(_,i)=>h.cache.stillFrame('/old'+i));
  await tick(); assert.equal(h.decodes(),2); h.cache.clear();
  const fresh=h.cache.stillFrame('/fresh'); resumes.splice(0).forEach(resume=>resume());
  await tick(); assert.equal(h.decodes(),3); resumes.shift()();
  assert.ok((await Promise.all(old)).every(frame=>frame===undefined));
  assert.ok(await fresh); assert.equal(h.cache.cachedFrame('/old0'),undefined); h.cache.clear();
});

for (const fault of ['infoFailure','decodeFailure']) {
  test('first-frame queue recovers all slots after '+fault,async()=>{
    const options={[fault]:true},h=frameHarness(options);
    const results=await Promise.all(Array.from({length:8},(_,i)=>h.cache.stillFrame('/broken'+i)));
    assert.ok(results.every(frame=>frame===undefined));
    options[fault]=false;
    assert.ok(await h.cache.stillFrame('/recovered')); h.cache.clear();
  });
}

test('a remounted thumbnail shares its replacement job instead of stale cancelled output',async()=>{
  const resumes=[],h=frameHarness({wait:()=>new Promise(resolve=>resumes.push(resolve))});
  h.cache.retain('/same'); const old=h.cache.stillFrame('/same'); await tick();
  h.cache.release('/same'); h.cache.retain('/same');
  const replacement=h.cache.stillFrame('/same'),shared=h.cache.stillFrame('/same');
  assert.equal(replacement,shared); await tick(); assert.equal(h.decodes(),2);
  resumes[0](); assert.equal(await old,undefined);
  assert.equal(h.cache.stillFrame('/same'),replacement);
  resumes[1](); const frame=await replacement; assert.ok(frame);
  assert.equal(h.cache.cachedFrame('/same'),frame); assert.equal(h.frames[0].released,1);
  h.cache.release('/same'); h.cache.clear(); assert.equal(frame.released,1);
});
