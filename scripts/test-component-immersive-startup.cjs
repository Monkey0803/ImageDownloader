const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');
const abilityFile = path.resolve(__dirname, '../entry/src/main/ets/entryability/EntryAbility.ets');

function harness({ unavailable = false, deferLoad = false } = {}) {
  const events = [];
  let fullScreenCalls = 0, loaded = false, pendingLoad;
  const mocks = {};
  // Unused lifecycle dependencies are isolated; run the production startup and teardown methods.
  const source = fs.readFileSync(abilityFile, 'utf8');
  for (const match of source.matchAll(/from '(\.\.[^']+)'/g)) {
    mocks[path.resolve(path.dirname(abilityFile), match[1] + '.ets')] = {};
  }
  const modulePath = name => path.resolve(path.dirname(abilityFile), '../service/' + name + '.ets');
  mocks[modulePath('SafeAreaController')] = { safeArea: {
    attach: target => { assert.equal(target, main); assert.equal(loaded, true); events.push('attach-insets'); },
    detach: () => events.push('detach-insets'), refresh: () => events.push('refresh-insets')
  } };
  mocks[modulePath('SystemBars')] = { SystemBars: { refreshTheme: () => events.push('theme') } };
  mocks[modulePath('FoldState')] = { foldState: {
    attach: async () => { events.push('attach-fold'); }, detach: () => events.push('detach-fold')
  } };
  mocks['@kit.AbilityKit'] = { UIAbility: class {} };
  mocks['@kit.ArkUI'] = {};
  mocks['@kit.ArkWeb'] = {};
  mocks['@kit.PerformanceAnalysisKit'] = { hilog: { info() {}, error() {} } };
  mocks['@monkey0803/toast-kit'] = { Toast: { init: () => events.push('toast') } };
  const main = { setWindowLayoutFullScreen: async () => { fullScreenCalls++; } };
  const stage = {
    getMainWindowSync: () => { if (unavailable) throw Error('not ready'); return main; },
    loadContent: (page, callback) => {
      assert.equal(page, 'pages/Index'); events.push('load-content');
      pendingLoad = () => { loaded = true; callback({ code: 0 }); };
      if (!deferLoad) pendingLoad();
    }
  };
  const Ability = loader(mocks)(abilityFile).default;
  const ability = new Ability();
  ability.context = {};
  return { ability, stage, events, completeLoad: () => pendingLoad(), fullScreenCalls: () => fullScreenCalls };
}

test('component immersive startup waits for content readiness without changing global fullscreen mode', () => {
  const h = harness();
  h.ability.onWindowStageCreate(h.stage);
  assert.equal(h.fullScreenCalls(), 0);
  for (const event of ['attach-insets', 'theme', 'load-content']) {
    assert.equal(h.events.filter(item => item === event).length, 1, event + ' runs exactly once');
  }
  assert.ok(h.events.indexOf('load-content') < h.events.indexOf('attach-insets'));
  assert.ok(h.events.indexOf('load-content') < h.events.indexOf('theme'));
  h.ability.onWindowStageDestroy();
  assert.equal(h.events.filter(event => event === 'detach-insets').length, 1);
  assert.equal(h.events.filter(event => event === 'detach-fold').length, 1);
});

test('an unavailable inset source does not prevent the page from loading or leak a window listener', () => {
  const h = harness({ unavailable: true });
  h.ability.onWindowStageCreate(h.stage);
  assert.ok(h.events.includes('load-content'));
  assert.ok(!h.events.includes('attach-insets'));
  h.ability.onWindowStageDestroy();
  assert.ok(!h.events.includes('detach-insets'));
  assert.equal(h.fullScreenCalls(), 0);
});

test('a late content callback cannot attach listeners after its window stage was destroyed', () => {
  const h = harness({ deferLoad: true });
  h.ability.onWindowStageCreate(h.stage);
  assert.ok(!h.events.includes('attach-insets'));
  h.ability.onWindowStageDestroy();
  h.completeLoad();
  assert.ok(!h.events.includes('attach-insets'));
  assert.ok(!h.events.includes('attach-fold'));
  assert.ok(!h.events.includes('theme'));
});
