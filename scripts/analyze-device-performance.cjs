#!/usr/bin/env node
const fs = require('node:fs');
const { analyzeCsv } = require('./lib/device-metrics.cjs');
const [input, target = 'com.example.imagedownloader'] = process.argv.slice(2);
if (!input) throw new Error('Usage: node scripts/analyze-device-performance.cjs smartperf.csv [package]');
console.log(JSON.stringify(analyzeCsv(fs.readFileSync(input, 'utf8'), { packageName: target }), null, 2));
