const assert = require('node:assert/strict');
const path = require('node:path');
const { test } = require('node:test');
const { loader } = require('./lib/arkts-test-loader.cjs');
const tick = () => new Promise(resolve => setImmediate(resolve));
function harness() {
  let color = 0xff171a21;
  const properties = [], enabled = [];
  const target = {
    getWindowSystemBarProperties: () => ({ statusBarContentColor: '#FF171A21', navigationBarContentColor: '#FF171A21' }),
    setWindowSystemBarProperties: async value => { properties.push(value); },
    setWindowSystemBarEnable: async value => { enabled.push(value); },
    setSpecificSystemBarEnabled: async () => {}
  };
  const context = { resourceManager: { getColorByNameSync: name => { assert.equal(name, 'font_primary'); return color; } } };
  const load = loader({ '@kit.ArkUI': { window: { getLastWindow: async () => target } } });
  const { SystemBars: bars } = load(path.resolve(__dirname, '../entry/src/main/ets/service/SystemBars.ets'));
  return { bars, context, properties, enabled, color(value) { color = value; } };
}
test('system foreground follows the resolved application color resources', async () => {
  const h = harness();
  h.bars.refreshTheme(h.context); await tick();
  assert.equal(h.properties.at(-1).statusBarContentColor, '#ff171a21');
  h.color(0xfff3f4f6); h.bars.refreshTheme(h.context); await tick();
  assert.equal(h.properties.at(-1).statusBarContentColor, '#fff3f4f6');
  assert.equal(h.properties.at(-1).navigationBarContentColor, '#fff3f4f6');
});
test('immersive owners remain white and restore the latest theme after the last owner leaves', async () => {
  const h = harness(); h.bars.refreshTheme(h.context); await tick();
  h.bars.enter('viewer', h.context); h.bars.enter('compare', h.context); await tick();
  assert.equal(h.properties.at(-1).statusBarContentColor, '#FFFFFFFF');
  const count = h.properties.length;
  h.color(0xfff3f4f6); h.bars.refreshTheme(h.context); await tick();
  h.bars.leave('viewer', h.context); await tick(); assert.equal(h.properties.length, count);
  h.bars.leave('compare', h.context); await tick();
  assert.equal(h.properties.at(-1).statusBarContentColor, '#fff3f4f6');
  assert.deepEqual(h.enabled, [[], ['status', 'navigation']]);
});
test('queued theme and rapid immersive entry/exit finish with the normal theme', async () => {
  const h = harness();
  h.bars.refreshTheme(h.context); h.bars.enter('viewer', h.context);
  h.color(0xfff3f4f6); h.bars.refreshTheme(h.context); h.bars.leave('viewer', h.context);
  await tick(); assert.equal(h.properties.at(-1).statusBarContentColor, '#fff3f4f6');
});
test('unavailable color resources do not override the existing system foreground', async () => {
  const h = harness(); h.context.resourceManager.getColorByNameSync = () => { throw Error('not ready'); };
  h.bars.refreshTheme(h.context); await tick(); assert.equal(h.properties.length, 0);
});
