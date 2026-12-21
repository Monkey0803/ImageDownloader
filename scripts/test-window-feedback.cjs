const assert = require('node:assert/strict');
const path = require('node:path');
const { test } = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');
const ets = name => path.resolve(__dirname, '../entry/src/main/ets/' + name + '.ets');

function latch() {
  const toast = loader({
    '@kit.ArkUI': {}, '@kit.BasicServicesKit': {},
    '@kit.PerformanceAnalysisKit': { hilog: { warn() {}, debug() {} } }
  })(path.resolve(__dirname, '../../HAR/toast-kit/Index.ets'));
  const { ToastLatch } = loader({
    toast_kit: toast,
    [ets('theme/Tokens')]: { Motion: { toast: 2600 }, Space: { s12: 12 } },
    [ets('theme/Metrics')]: { SCREEN_INSETS: { keyboardHeight: 240 } }
  })(ets('util/Toast'));
  return new ToastLatch();
}

test('replacement and release cancel only their own toast even if IDs arrive out of order', async () => {
  const pending = [], closed = [];
  const action = {
    openToast: options => new Promise(resolve => pending.push({ options, resolve })),
    closeToast: id => closed.push(id)
  };
  const owner = latch();
  owner.bind({ getPromptAction: () => action }, () => 40);
  owner.show('a');
  owner.show('b');
  assert.deepEqual(pending[1].options, { message: 'b', duration: 2600, bottom: '252vp' });
  pending[1].resolve(0);
  await Promise.resolve();
  assert.deepEqual(closed, []);
  owner.release();
  owner.release();
  owner.show('c');
  pending[0].resolve(2);
  await Promise.resolve();
  assert.deepEqual(closed, [0, 2]);
  assert.equal(pending.length, 2);
});

test('toast failures from a closing UI context do not break the page', async () => {
  const owner = latch();
  owner.bind({ getPromptAction() { throw new Error('destroyed'); } }, () => 0);
  owner.show('a');
  owner.bind({ getPromptAction: () => ({ openToast: async () => { throw new Error('closed'); } }) }, () => 0);
  owner.show('b');
  owner.release();
  await new Promise(resolve => setImmediate(resolve));
});

test('float permission is requested only with tasks and denial releases the subscription', async () => {
  const requests = [], listeners = new Set();
  const store = { downloads: [], batches: [], subscribe: fn => listeners.add(fn), unsubscribe: fn => listeners.delete(fn) };
  const { FloatDownload, FLOAT_DOWNLOAD_STATE } = loader({
    '@kit.AbilityKit': { abilityAccessCtrl: {
      GrantStatus: { PERMISSION_GRANTED: 0 },
      createAtManager: () => ({ requestPermissionsFromUser: async (_, permissions) => {
        requests.push(permissions);
        return { authResults: [-1] };
      } })
    } },
    '@kit.ArkUI': { floatView: { isFloatViewEnabled: () => true } },
    [ets('service/DownloadStore')]: { DownloadStore: store },
    [ets('widget/WidgetSnapshot')]: { WidgetSnapshot: { from: () => ({ targetId: 'task' }) } }
  })(ets('service/FloatDownload'));
  assert.equal(await FloatDownload.start({}), '暂无下载任务');
  assert.deepEqual(requests, []);
  store.downloads.push({});
  assert.equal(await FloatDownload.start({}), '未获得闪控窗权限');
  assert.deepEqual(requests, [['ohos.permission.FLOAT_VIEW']]);
  assert.equal(listeners.size, 0);
  assert.equal(FLOAT_DOWNLOAD_STATE.starting, false);
});
