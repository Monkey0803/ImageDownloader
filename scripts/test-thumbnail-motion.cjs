const assert = require('node:assert/strict');
const { test } = require('node:test');
const path = require('node:path');
const { loader } = require('./lib/arkts-test-loader.cjs');
function harness() {
  const { ThumbnailMotionBudget } = loader({})(path.resolve(__dirname, '../entry/src/main/ets/service/ThumbnailMotionBudget.ets'));
  let clock = 0, sequence = 0; const timers = new Map();
  const budget = new ThumbnailMotionBudget((action, delay) => { timers.set(++sequence, { action, at: clock + delay }); return sequence; }, id => timers.delete(id));
  const advance = ms => { const end = clock + ms; for (;;) { const next = [...timers].sort((a,b) => a[1].at-b[1].at)[0]; if (!next || next[1].at > end) break; clock = next[1].at; timers.delete(next[0]); next[1].action(); } clock = end; };
  return { budget, advance, timers };
}
test('visible motion settles before playback and never exceeds two concurrent players', () => {
  const h = harness(), states = Array(7).fill(false); let peak = 0;
  for (let i=0;i<7;i++) h.budget.request(enabled => { states[i]=enabled; peak=Math.max(peak,states.filter(Boolean).length); });
  h.advance(349); assert.equal(states.filter(Boolean).length, 0);
  h.advance(1); assert.equal(states.filter(Boolean).length, 2);
  h.advance(16000); assert.equal(peak, 2);
});
test('idle rotation eventually gives every visible thumbnail a turn', () => {
  const h=harness(), played=new Set();
  for (let i=0;i<7;i++) h.budget.request(enabled => { if (enabled) played.add(i); });
  h.advance(350+16000); assert.equal(played.size,7);
});
test('scroll/background cancellation stops playback and all timers without late grants', () => {
  const h=harness(), states=Array(6).fill(false);
  const tickets=states.map((_,i)=>h.budget.request(enabled => { states[i]=enabled; }));
  h.advance(350); assert.equal(states.filter(Boolean).length,2);
  for(const ticket of tickets) h.budget.release(ticket);
  assert.equal(states.filter(Boolean).length,0); assert.equal(h.timers.size,0);
  h.advance(20000); assert.equal(states.filter(Boolean).length,0);
  const cancelled=h.budget.request(()=>assert.fail('cancelled settling thumbnail must never play'));
  h.budget.release(cancelled); h.advance(1000); assert.equal(h.timers.size,0);
});
test('a departed visible player yields its slot without restarting the other active player', () => {
  const h=harness(), events=[[],[],[]];
  const tickets=events.map(log=>h.budget.request(enabled=>log.push(enabled)));
  h.advance(350); h.budget.release(tickets[0]);
  assert.deepEqual(events,[[true,false],[true],[true]]);
  tickets.forEach(t=>h.budget.release(t)); assert.equal(h.timers.size,0);
});

test('programmatic Idle scroll callbacks release the gallery motion gate', () => {
  const fs=require('node:fs'), ts=require('./lib/typescript.cjs');
  const text=fs.readFileSync(path.resolve(__dirname,'../entry/src/main/ets/view/screens/LibraryScreen.ets'),'utf8');
  const callback=text.match(/\.onDidScroll\((\(scrollOffset: number, state: ScrollState\): void => \{[\s\S]*?\n      \})\)/);
  assert.ok(callback,'production state-aware scroll callback');
  const code=ts.transpileModule('function bind() { return '+callback[1]+'; }',{}).outputText;
  const bind=new Function('ScrollState',code+'; return bind;')({Idle:0,Scroll:1,Fling:2});
  let marks=0;
  const screen={motionScrolling:false, library:{markScrolled(){marks++;}}};
  const handler=bind.call(screen);
  handler(10,1); assert.equal(screen.motionScrolling,true);
  handler(100,0); assert.equal(screen.motionScrolling,false); assert.equal(marks,2);
});

test('real Thumb controller releases playback when hidden, replaced, disabled or destroyed', () => {
  const fs=require('node:fs'), ts=require('./lib/typescript.cjs');
  const text=fs.readFileSync(path.resolve(__dirname,'../entry/src/main/ets/view/Thumb.ets'),'utf8');
  const start=text.indexOf('export struct Thumb {'), end=text.indexOf('\n  build() {',start);
  assert.ok(start>=0 && end>start);
  const controller=text.slice(start,end).replace('export struct Thumb {','class Thumb {')
    .replace(/@Monitor\([^)]*\)\s*/g,'').replace(/@(Require|Param|Event|Local)\b\s*/g,'')+'\n}\nreturn new Thumb();';
  const code=ts.transpileModule(controller,{compilerOptions:{target:ts.ScriptTarget.ES2020}}).outputText;
  const h=harness();
  const thumb=new Function('ImageFit','THUMBNAIL_MOTION','ThumbnailRequest','StillFrames',code)(
    {Cover:1,Contain:2},h.budget,class {cancel(){}},{retain(){},release(){},cachedFrame(){return {};}});
  thumb.src='file:///a.gif'; thumb.firstFramePath='/a.gif'; thumb.motion=true;
  thumb.aboutToAppear(); h.advance(350); assert.equal(thumb.motionPlaying,true);
  thumb.motion=false; thumb.onMotionChanged(); assert.equal(thumb.motionPlaying,false);
  thumb.motion=true; thumb.onMotionChanged(); h.advance(350); assert.equal(thumb.motionPlaying,true);
  thumb.src='file:///b.gif'; thumb.onSourceChanged(); assert.equal(thumb.motionPlaying,false);
  thumb.aboutToDisappear(); h.advance(5000); assert.equal(thumb.motionPlaying,false); assert.equal(h.timers.size,0);
});
