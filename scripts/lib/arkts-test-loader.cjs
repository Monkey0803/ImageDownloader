const fs = require('node:fs');
const path = require('node:path');
const ts = require('./typescript.cjs');

function loader(mocks = {}) {
  const modules = new Map();
  class MockWaterFlowSections {
    constructor() { this.sections = []; }
    splice(start, deleteCount, sections) { this.sections.splice(start, deleteCount, ...sections); }
  }
  function load(filename) {
    if (Object.hasOwn(mocks, filename)) return mocks[filename];
    if (modules.has(filename)) return modules.get(filename).exports;
    const module = { exports: {} };
    modules.set(filename, module);
    const output = ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
      compilerOptions: {
        target: ts.ScriptTarget.ES2020,
        module: ts.ModuleKind.CommonJS,
        experimentalDecorators: true
      }
    }).outputText;
    const localRequire = (id) => {
      if (Object.hasOwn(mocks, id)) return mocks[id];
      // Most host tests never exercise secure storage; keep the native boundary inert.
      // Tests for session persistence must pass their own AssetStoreKit mock.
      if (id === '@kit.AssetStoreKit') return { asset: {} };
      if (id === '@kit.ArkTS') return { util: { TextEncoder, TextDecoder }, url: { URL } };
      if (!id.startsWith('.')) throw new Error('Unmocked native import: ' + id);
      return load(path.resolve(path.dirname(filename), id + '.ets'));
    };
    new Function('require', 'exports', 'module', 'ObservedV2', 'Trace', 'Computed', 'Monitor',
      'Scroller', 'WaterFlowSections', 'canIUse', output)(localRequire, module.exports, module,
      (value) => value, () => {}, () => {}, () => {}, class {}, MockWaterFlowSections,
      mocks.canIUse || (() => true));
    return module.exports;
  }
  return load;
}

module.exports = { loader };
