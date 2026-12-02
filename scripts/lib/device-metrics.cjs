// SmartPerf raw CSV: fpsJitters ns, currentNow mA, voltageNow microvolts.
// Metrics are workload frame intervals and whole-device battery power, not CPU/GPU render time.
function csvRows(text) {
  const rows = []; let row = [], field = '', quoted = false;
  text = text.replace(/^\uFEFF/, '');
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (c === '"') {
      if (quoted && text[i + 1] === '"') { field += '"'; i++; }
      else if (quoted || field.length === 0) quoted = !quoted;
      else throw new Error('Malformed CSV quote');
    } else if (c === ',' && !quoted) { row.push(field); field = ''; }
    else if ((c === '\n' || c === '\r') && !quoted) {
      if (c === '\r' && text[i + 1] === '\n') i++;
      row.push(field); if (row.some(x => x.length > 0)) rows.push(row);
      row = []; field = '';
    } else field += c;
  }
  if (quoted) throw new Error('Unterminated CSV field');
  if (field.length || row.length) { row.push(field); rows.push(row); }
  if (rows.length < 2) throw new Error('CSV has no samples');
  const headers = rows.shift();
  if (new Set(headers.filter(Boolean)).size !== headers.filter(Boolean).length) throw new Error('Duplicate CSV headers');
  return rows.map(values => {
    if (values.length !== headers.length) throw new Error('CSV column count mismatch');
    return Object.fromEntries(headers.map((name, i) => [name, values[i]]).filter(([name]) => name));
  });
}

function percentile(values, fraction) {
  if (!values.length) return null;
  const sorted = values.slice().sort((a, b) => a - b);
  return sorted[Math.max(0, Math.ceil(fraction * sorted.length) - 1)];
}
function numeric(value) {
  if (value === undefined || String(value).trim() === '') return null;
  const n = Number(value); return Number.isFinite(n) ? n : null;
}
function summarize(values) {
  return { count: values.length, min: values.length ? values.reduce((a, b) => Math.min(a, b), Infinity) : null,
    p50: percentile(values, .5), p95: percentile(values, .95), p99: percentile(values, .99),
    max: values.length ? values.reduce((a, b) => Math.max(a, b), -Infinity) : null };
}

function analyzeCsv(text, options = {}) {
  const rows = csvRows(text);
  if (!options.packageName) throw new Error('Expected target package is required');
  const packages = [...new Set(rows.map(row => row.ProcAppName))];
  if (packages.some(pkg => pkg !== options.packageName)) throw new Error('CSV includes another or unknown package');
  const frames = []; let invalidFrames = 0;
  const powers = []; const sampleTimes = []; const currents = [], temperatures = [], pss = [], refresh = [];
  let invalidPowerSamples = 0;
  for (const row of rows) {
    for (const value of String(row.fpsJitters ?? '').split(';;').filter(x => x.trim() !== '')) {
      const ns = numeric(value);
      if (ns === null || ns <= 0) invalidFrames++;
      else frames.push(ns / 1e6);
    }
    const i = numeric(row.currentNow), v = numeric(row.voltageNow), t = numeric(row.timestamp ?? row.timeStamp);
    if (t !== null) sampleTimes.push(t);
    if (i === null || v === null || v <= 0 || t === null) invalidPowerSamples++;
    else { currents.push(i); powers.push({ t, mw: Math.abs(i) * v / 1e6 }); }
    for (const [key, result] of [['Battery', temperatures], ['pss', pss], ['refreshrate', refresh]]) {
      const value = numeric(row[key]); if (value !== null) result.push(value);
    }
  }
  let energy = 0, integratedMs = 0, gaps = 0;
  const maxGapMs = options.maxGapMs ?? 2500;
  if (!(maxGapMs > 0)) throw new Error('maxGapMs must be positive');
  for (let index = 1; index < powers.length; index++) {
    const previous = powers[index - 1], next = powers[index], dt = next.t - previous.t;
    if (dt <= 0) throw new Error('Power sample timestamps must strictly increase');
    if (dt > maxGapMs) { gaps++; continue; }
    energy += (previous.mw + next.mw) / 2 * dt / 3600000;
    integratedMs += dt;
  }
  for (let index = 1; index < sampleTimes.length; index++) {
    if (sampleTimes[index] <= sampleTimes[index - 1]) throw new Error('CSV timestamps must strictly increase');
  }
  const durationMs = sampleTimes.length > 1 ? sampleTimes.at(-1) - sampleTimes[0] : 0;
  return {
    package: options.packageName, rows: rows.length,
    process_ids: [...new Set(rows.map(row => row.ProcId).filter(Boolean))],
    frame_intervals_ms: { ...summarize(frames), invalid: invalidFrames,
      above_16_667_ms: frames.filter(x => x > 1000 / 60).length,
      above_33_333_ms: frames.filter(x => x > 1000 / 30).length,
      definition: 'nearest-rank percentiles of all reported positive frame intervals; no large intervals trimmed' },
    battery_power: { unit: 'mW; mWh', scope: 'whole-device |battery current|*voltage; discharge interpretation requires verified unplugged state',
      sample_count: powers.length, invalid_samples: invalidPowerSamples, gaps,
      valid_sample_fraction: powers.length / rows.length, invalid_timestamp_rows: rows.length - sampleTimes.length,
      duration_s: durationMs / 1000, integrated_s: integratedMs / 1000,
      coverage: durationMs ? integratedMs / durationMs : 0,
      energy_mwh: integratedMs ? energy : null,
      time_weighted_mean_mw: integratedMs ? energy * 3600000 / integratedMs : null },
    current_ma: summarize(currents), battery_temperature_c: summarize(temperatures),
    process_pss_kb: summarize(pss), refresh_hz: summarize(refresh)
  };
}
module.exports = { csvRows, percentile, analyzeCsv };
