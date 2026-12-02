const assert = require('node:assert/strict');
const { test } = require('node:test');
const { analyzeCsv, csvRows, percentile } = require('./lib/device-metrics.cjs');
const header = 'ProcAppName,ProcId,timestamp,fpsJitters,currentNow,voltageNow,Battery,pss,refreshrate\n';
const target = { packageName: 'app' };
test('CSV preserves quoted frame series, commas, escaped quotes and CRLF', () => {
  assert.deepEqual(csvRows('a,b\r\n"a,b","x""y"\r\n'), [{ a: 'a,b', b: 'x"y' }]);
  assert.throws(() => csvRows('a,b\n"bad,x'), /Unterminated/);
  assert.throws(() => csvRows('a,b\nx'), /column/);
});
test('nearest-rank P95 retains real long frame intervals rather than averaging FPS', () => {
  const result = analyzeCsv(header + 'app,1,1000,"10000000;;20000000;;900000000",-100,4000000,30,100,120\n' +
    'app,1,2000,0;;-1;;broken,-200,4000000,31,120,120\n', target);
  assert.equal(result.frame_intervals_ms.p95, 900);
  assert.equal(result.frame_intervals_ms.invalid, 3);
  assert.equal(percentile(Array.from({ length: 100 }, (_, i) => i + 1), .95), 95);
});
test('power uses microvolts and milliamps, integrates trapezoids and reports whole-device scope', () => {
  const result = analyzeCsv(header + 'app,1,1000,, -100,4000000,30,100,60\n' +
    'app,1,2000,, -200,4000000,30,100,60\n', target).battery_power;
  assert.equal(result.time_weighted_mean_mw, 600);
  assert.equal(result.energy_mwh, 600 / 3600);
  assert.equal(result.integrated_s, 1); assert.equal(result.coverage, 1);
});
test('missing power is rejected, long gaps are not bridged, timestamps and package are validated', () => {
  const text = header + 'app,1,1000,,-100,4000000,30,100,60\napp,1,2000,,-100,4000000,30,100,60\n' +
    'app,1,6000,,-100,4000000,30,100,60\napp,1,7000,,-100,-1,30,100,60\n';
  const result = analyzeCsv(text, target).battery_power;
  assert.equal(result.gaps, 1); assert.equal(result.invalid_samples, 1); assert.equal(result.coverage, 1 / 6);
  assert.throws(() => analyzeCsv(text, { packageName: 'other' }), /package/);
  assert.throws(() => analyzeCsv(header + 'app,1,1000,,-1,4000000,30,100,60\napp,1,1000,,-1,4000000,30,100,60\n', target), /increase/);
});

test('leading and trailing missing power remain inside the reported acquisition window', () => {
  const text = header + 'app,1,1000,,,4000000,30,100,60\n' +
    'app,1,2000,,-100,4000000,30,100,60\napp,1,3000,,-100,4000000,30,100,60\n' +
    'app,1,4000,,-100,,30,100,60\n';
  const power = analyzeCsv(text, target).battery_power;
  assert.equal(power.duration_s, 3); assert.equal(power.integrated_s, 1);
  assert.equal(power.coverage, 1 / 3); assert.equal(power.valid_sample_fraction, .5);
});
