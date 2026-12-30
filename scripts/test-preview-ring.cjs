const assert = require('node:assert/strict');
const { test } = require('node:test');
const ts = require('./lib/typescript.cjs');
const source = require('node:fs').readFileSync(
  require('node:path').join(__dirname, '../entry/src/main/ets/util/PreviewRingLayout.ets'), 'utf8');
const compiled = ts.transpile(source, { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 });
const { PreviewRingLayout: ring } = require('node:vm').runInNewContext(compiled + '\nexports', { exports: {} });

test('bounded unique cards, shortest paths and seamless wrapping', () => {
  for (const n of [2, 3, 4, 5, 18, 19, 20, 10000]) {
    for (const center of [-1, 0, n - 1, n + 2]) {
      const indices = ring.visible(center, n);
      assert.equal(new Set(indices).size, Math.min(n, ring.capacity));
      for (const i of indices) {
        const d = ring.distance(i, center, n);
        assert.ok(Math.abs(d) <= n / 2);
        assert.equal(ring.wrap(center + d, n), i);
      }
    }
  }
  assert.equal(ring.distance(0, 19, 20), 1);
  assert.equal(ring.distance(19, 0, 20), -1);
});

test('flings cross several cards, stop snaps locally and reverse is symmetric', () => {
  assert.equal(ring.destination(3.4, 0, .28), 3);
  assert.equal(ring.destination(3.6, 0, .28), 4);
  assert.equal(ring.destination(0, 30, .28), 4);
  assert.equal(ring.destination(0, -30, .28), -4);
  assert.ok(ring.destination(0, 10000, .28) < ring.capacity / 2);
});

test('center fits, fast motion preserves crop, neighbours stay within viewport', () => {
  for (const w of [296, 336, 568, 792]) for (const h of [165, 640]) {
    for (const ratio of [.1, .5625, 1, 1.5, 5]) {
      const front = ring.pose(0, 19, w, h, ratio, 1);
      assert.ok(Math.abs(front.width / front.height - ratio) < .001);
      assert.ok(front.width <= w * .6 && front.y + front.height / 2 <= h / 2);
      const fast = ring.pose(0, 19, w, h, ratio, 0);
      assert.equal(fast.width / fast.height, 1.5);
      for (const n of [2, 3, 4, 5, 6, 18, 19]) for (let i = 0; i <= n * 50; i++) {
        const p = ring.pose(i / 100, n, w, h, ratio, 1);
        assert.ok(Math.abs(p.y) + p.height / 2 <= h / 2);
        assert.ok(Math.abs(p.x) + Math.abs(Math.cos(p.yaw * Math.PI / 180)) * p.width / 2 <= w / 2);
      }
    }
  }
});

test('portrait center leaves a visible rear row at the measured 360vp viewport', () => {
  const w = 336;
  const portrait = ring.pose(0, 19, w, 640, 9 / 16, 1);
  const rear = ring.pose(9, 19, w, 640, 1, 1);
  assert.equal(portrait.width, w * .6);
  assert.ok(portrait.y - portrait.height / 2 > rear.y - rear.height / 2);
  assert.ok(portrait.depth > rear.depth);
});

// Drive the real component callbacks without native rendering or wall-clock timers.
function controller(reduced = false) {
  const file = require('node:path').join(__dirname, '../entry/src/main/ets/view/PreviewRing.ets');
  const view = require('node:fs').readFileSync(file, 'utf8');
  const begin = view.indexOf('export struct PreviewRing {');
  const body = view.slice(begin, view.indexOf('  build()', begin))
    .replace('export struct', 'class').replace(/@(Param|Event|Local|Require)\s+/g, '') + '}';
  const TouchType = { Down: 0, Up: 1, Cancel: 2 };
  const Ring = require('node:vm').runInNewContext(ts.transpile(body, { target: ts.ScriptTarget.ES2020 }) +
    '\nPreviewRing', { PreviewRingLayout: ring, uiMotion: { reduced }, Motion: { normal: 200, overlay: 280 }, TouchType });
  const viewModel = new Ring();
  viewModel.panels = { ringIndex: 0 };
  viewModel.slides = Array.from({ length: 30 }, (_, id) => ({ id }));
  viewModel.stageWidth = 300;
  viewModel.getUIContext = () => ({ createAnimator: () => ({ play() {}, cancel() {} }) });
  viewModel.aboutToAppear();
  return viewModel;
}

test('press during fling freezes it, ignores stale callbacks and consumes the first click', () => {
  const view = controller();
  let opened = 0;
  view.onExit = () => opened++;
  view.release({ velocityX: -4000 });
  const old = view.ringAnimator;
  old.onFrame(.3);
  const current = view.ringPosition;
  view.touch({ type: 0, touches: [{}] });
  old.onFrame(.8);
  old.onFinish();
  assert.equal(view.ringPosition, current);
  view.touch({ type: 1, touches: [] });
  view.select(view.center);
  assert.equal(opened, 0);
  view.ringAnimator.onFinish();
  assert.equal(view.panels.ringIndex, Math.round(current));
  view.touch({ type: 0, touches: [{}] });
  view.select(view.center);
  assert.equal(opened, 1);
});

test('reverse drag starts at interrupted position and teardown cancels later changes', () => {
  const view = controller();
  view.select(29);
  view.ringAnimator.onFrame(.5);
  assert.equal(view.ringPosition, -.75);
  view.touch({ type: 0, touches: [{}] });
  view.drag({ offsetX: -108, velocityX: -3000 });
  assert.equal(view.ringPosition, .25);
  assert.equal(view.expansion, 0);
  view.release({ velocityX: -3000 });
  const stale = view.ringAnimator;
  view.aboutToDisappear();
  stale.onFinish();
  assert.equal(view.panels.ringIndex, 0);
});

test('reduced motion goes directly to one neighbour, without inertia', () => {
  const view = controller(true);
  view.release({ velocityX: 4000, offsetX: 180 });
  assert.equal(view.panels.ringIndex, 29);
  assert.equal(view.ringAnimator, undefined);
});
