#!/usr/bin/env node
// Host algorithm/serialization benchmark, never a device frame-time or power measurement.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { performance } = require('node:perf_hooks');
const { loader } = require('./lib/arkts-test-loader.cjs');
const root = process.env.BENCHMARK_SOURCE || path.resolve(__dirname, '../entry/src/main/ets');
const ets = name => path.join(root, name + '.ets');
const count = Number(process.env.BENCHMARK_ITEMS || 1000);
if (!Number.isInteger(count) || count < 1 || count > 100000) throw new Error('Invalid BENCHMARK_ITEMS');
const listeners = new Set();
const store = { downloads: [], exists: () => true,
  subscribe: fn => listeners.add(fn), unsubscribe: fn => listeners.delete(fn) };
const load = loader({ '@kit.AbilityKit': { common: {} },
  '@kit.CoreFileKit': { fileUri: { getUriFromPath: p => 'file://' + p } },
  [ets('service/DownloadStore')]: { DownloadStore: store },
  [ets('service/FileActions')]: {}, [ets('theme/Tokens')]: { kindOf: () => '图片' } });
const { DownloadItem, SavedState } = load(ets('model/Models'));
const { ViewerViewModel } = load(ets('viewmodel/ViewerViewModel'));
const { StoreState } = load(ets('service/StoreState'));
const { DownloadAdmission } = load(ets('service/DownloadAdmission'));
for (let i = 0; i < count; i++) {
  const item = new DownloadItem();
  Object.assign(item, { id: String(i), name: i + '.jpg', url: 'https://fixture.invalid/' + i,
    path: '/fixture/' + i + '.jpg', status: 'completed', size: 1024, finishedAt: i + 1 });
  store.downloads.push(item);
}
const ids = store.downloads.map(x => x.id);
const pictures = store.downloads.map(x => ({ selected: true, kind: x.kind, url: x.url }));
function measure(fn, rounds) {
  for (let i = 0; i < 10; i++) fn(i);
  const samples = [];
  for (let i = 0; i < rounds; i++) { const start = performance.now(); fn(i); samples.push(performance.now() - start); }
  samples.sort((a, b) => a - b);
  return { p50_ms: +samples[Math.floor(samples.length * .5)].toFixed(4),
    p95_ms: +samples[Math.min(samples.length - 1, Math.floor(samples.length * .95))].toFixed(4) };
}
const vm = new ViewerViewModel();
vm.start({ id: '0', ids });
const progress = measure(() => listeners.forEach(fn => fn('progress')), 100);
const changePage = measure(i => vm.setIndex(i % count), 100);
vm.stop();
const open = measure(() => { const v = new ViewerViewModel(); v.start({ id: '0', ids }); v.stop(); }, 30);
const admission = measure(() => DownloadAdmission.plan(pictures, store.downloads, store.exists), 30);
const state = new SavedState(); state.downloads = store.downloads;
let serialized;
const serialize = measure(() => { serialized = StoreState.serialize(state); }, 30);
const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'image-downloader-bench-'));
let atomicWrite;
try {
  atomicWrite = measure(() => {
    fs.writeFileSync(path.join(temp, 'state.tmp'), serialized);
    fs.renameSync(path.join(temp, 'state.tmp'), path.join(temp, 'state.json'));
  }, 30);
} finally { fs.rmSync(temp, { recursive: true, force: true }); }
console.log(JSON.stringify({ environment: { runtime: process.version, platform: process.platform,
  arch: process.arch, items: count, measurement: 'host algorithms; native IO and UI mocked except atomicWrite' },
  open, progress, changePage, admission, serialize, atomicWrite, state_bytes: Buffer.byteLength(serialized) }, null, 2));
