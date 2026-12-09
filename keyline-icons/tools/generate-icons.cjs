#!/usr/bin/env node
/* Generate individual HarmonyOS components from Keyline's pinned source. */
const childProcess = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const PINNED_COMMIT = 'e92f8f5e3f5bfe99851fd48ebf0f3e7f1ae7d526';
const EXPECTED_COUNT = 2429;
const COMPONENT_DIR = path.join(ROOT, 'src/main/ets/icons');
const INDEX_FILE = path.join(ROOT, 'src/main/ets/Index.ets');
const CATALOG_FILE = path.join(ROOT, 'catalog.json');

function help() {
  process.stdout.write('Usage: node keyline-icons/tools/generate-icons.cjs [--source <icons/stroke directory>] [--check]\n');
}

function parseArgs(args) {
  const options = { source: '', check: false, help: false };
  for (let i = 0; i < args.length; i++) {
    if (args[i] === '--source') {
      options.source = path.resolve(args[++i] || '');
    } else if (args[i] === '--check') {
      options.check = true;
    } else if (args[i] === '--help' || args[i] === '-h') {
      options.help = true;
    } else {
      throw new Error('Unknown argument: ' + args[i]);
    }
  }
  return options;
}

function fetchSource() {
  const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'keyline-icons-'));
  const archive = path.join(temp, 'upstream.tar.gz');
  const url = 'https://codeload.github.com/keyline-icons/keyline-icons/tar.gz/' + PINNED_COMMIT;
  childProcess.execFileSync('curl', ['-fL', '--retry', '2', '-o', archive, url], { stdio: 'inherit' });
  childProcess.execFileSync('tar', ['-xzf', archive, '-C', temp], { stdio: 'inherit' });
  const sourceRoot = path.join(temp, 'keyline-icons-' + PINNED_COMMIT, 'icons/stroke');
  if (!fs.existsSync(sourceRoot)) {
    fs.rmSync(temp, { recursive: true, force: true });
    throw new Error('Pinned source archive did not contain icons/stroke.');
  }
  return { sourceRoot, cleanup: () => fs.rmSync(temp, { recursive: true, force: true }) };
}

function attr(tag, name) {
  const match = new RegExp('(?:^|\\s)' + name + '="([^"]*)"').exec(tag);
  return match ? match[1] : '';
}

function validateSvg(name, svg) {
  const root = /<svg\b([^>]*)>/.exec(svg);
  if (!root || attr(root[1], 'viewBox') !== '0 0 24 24') {
    throw new Error(name + ': expected an SVG with a 0 0 24 24 viewBox.');
  }
  if (/<(?!\/?(?:svg|path)\b)[a-zA-Z][\w:-]*/.test(svg)) {
    throw new Error(name + ': unsupported SVG element.');
  }
  const pathTags = [...svg.matchAll(/<path\b([^>]*)\/?\s*>/g)];
  if (pathTags.length === 0) {
    throw new Error(name + ': no path geometry found.');
  }
  for (const match of pathTags) {
    const tag = match[1];
    if (!attr(tag, 'd')) {
      throw new Error(name + ': path is missing geometry data.');
    }
    const allowed = new Set(['d', 'fill', 'stroke', 'fill-rule', 'clip-rule']);
    for (const item of tag.matchAll(/(?:^|\s)([\w-]+)="([^"]*)"/g)) {
      if (!allowed.has(item[1])) {
        throw new Error(name + ': unsupported path attribute ' + item[1] + '.');
      }
    }
  }
  const rootAllowed = new Set(['xmlns', 'width', 'height', 'viewBox', 'fill', 'stroke', 'stroke-width', 'stroke-linecap', 'stroke-linejoin']);
  for (const item of root[1].matchAll(/(?:^|\s)([\w-]+)="([^"]*)"/g)) {
    if (!rootAllowed.has(item[1])) {
      throw new Error(name + ': unsupported root attribute ' + item[1] + '.');
    }
  }
}

function componentName(slug) {
  return slug.split('-').map((part) => part.charAt(0).toUpperCase() + part.slice(1)).join('') + 'Icon';
}

function generatedFiles(sourceRoot) {
  const names = fs.readdirSync(sourceRoot)
    .filter((name) => name.endsWith('.svg'))
    .map((name) => name.slice(0, -4))
    .sort();
  if (names.length !== EXPECTED_COUNT) {
    throw new Error('Expected ' + EXPECTED_COUNT + ' icons, found ' + names.length + '. Update the pinned source deliberately.');
  }
  const seenComponents = new Set();
  const files = new Map();
  const catalog = [];
  const exports = [];
  for (const slug of names) {
    const component = componentName(slug);
    if (seenComponents.has(component)) {
      throw new Error('Component export name collision for ' + slug + '.');
    }
    seenComponents.add(component);
    const svg = fs.readFileSync(path.join(sourceRoot, slug + '.svg'), 'utf8');
    validateSvg(slug, svg);
    const source = `import { ColorMetrics } from '@kit.ArkUI';
import util from '@ohos.util';
/** Keyline Icons rounded stroke icon: ${slug}. */
@ComponentV2
export struct ${component} {
  @Param iconSize: number = 24;
  @Param iconColor: ResourceColor = Color.Black;
  private readonly svg: string = ${JSON.stringify(svg)};

  private dataUri(): string {
    let resolvedColor: string = '#000000';
    try {
      resolvedColor = ColorMetrics.resourceColor(this.iconColor).color;
    } catch (error) {
      resolvedColor = '#000000';
    }
    const colorSvg: string = this.svg.replace(/currentColor/g, resolvedColor);
    const bytes: Uint8Array = util.TextEncoder.create('utf-8').encodeInto(colorSvg);
    const encoded: string = new util.Base64Helper().encodeToStringSync(bytes);
    return 'data:image/svg+xml;base64,' + encoded;
  }

  build() {
    Stack() {
      Image(this.dataUri())
        .width(this.iconSize)
        .height(this.iconSize)
        .objectFit(ImageFit.Contain)
    }
    .width(this.iconSize)
    .height(this.iconSize)
  }
}
`;
    files.set('src/main/ets/icons/' + slug + '.ets', source);
    exports.push(`export { ${component} } from './icons/${slug}';`);
    catalog.push({
      name: slug,
      component,
      importPath: '@yostar/keyline-icons/src/main/ets/icons/' + slug,
      previewUrl: 'https://keylineicons.com/icons'
    });
  }
  const header = `/* Generated from Keyline Icons at ${PINNED_COMMIT}. Do not edit by hand. */\n`;
  files.set('src/main/ets/Index.ets', header + exports.join('\n') + '\n');
  files.set('catalog.json', JSON.stringify({ source: 'keyline-icons/keyline-icons', commit: PINNED_COMMIT, style: 'stroke-rounded', icons: catalog }, null, 2) + '\n');
  return files;
}

function readCurrentFiles() {
  const current = new Map();
  function walk(dir, prefix) {
    if (!fs.existsSync(dir)) return;
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
      const full = path.join(dir, entry.name);
      const rel = prefix ? prefix + '/' + entry.name : entry.name;
      if (entry.isDirectory()) walk(full, rel);
      else current.set(rel, fs.readFileSync(full, 'utf8'));
    }
  }
  walk(COMPONENT_DIR, 'src/main/ets/icons');
  if (fs.existsSync(INDEX_FILE)) current.set('src/main/ets/Index.ets', fs.readFileSync(INDEX_FILE, 'utf8'));
  if (fs.existsSync(CATALOG_FILE)) current.set('catalog.json', fs.readFileSync(CATALOG_FILE, 'utf8'));
  return current;
}

function writeGenerated(files) {
  fs.rmSync(COMPONENT_DIR, { recursive: true, force: true });
  fs.rmSync(path.join(ROOT, 'src/main/resources/rawfile/icons'), { recursive: true, force: true });
  fs.rmSync(path.join(ROOT, 'src/main/ets/KeylineSvgIcon.ets'), { force: true });
  for (const [relative, content] of files) {
    const target = path.join(ROOT, relative);
    fs.mkdirSync(path.dirname(target), { recursive: true });
    fs.writeFileSync(target, content);
  }
}

function main() {
  const options = parseArgs(process.argv.slice(2));
  if (options.help) {
    help();
    return;
  }
  let sourceRoot = options.source;
  let cleanup = () => {};
  if (!sourceRoot) {
    const fetched = fetchSource();
    sourceRoot = fetched.sourceRoot;
    cleanup = fetched.cleanup;
  }
  try {
    const expected = generatedFiles(sourceRoot);
    if (options.check) {
      const current = readCurrentFiles();
      const missing = [...expected.keys()].filter((key) => !current.has(key));
      const stale = [...current.keys()].filter((key) => !expected.has(key));
      const changed = [...expected.keys()].filter((key) => current.has(key) && current.get(key) !== expected.get(key));
      if (missing.length || stale.length || changed.length) {
        throw new Error('Generated icon module is out of date: ' + missing.length + ' missing, ' + stale.length + ' stale, ' + changed.length + ' changed.');
      }
      process.stdout.write('Verified ' + expected.size + ' generated files for ' + EXPECTED_COUNT + ' icons.\n');
    } else {
      writeGenerated(expected);
      process.stdout.write('Generated ' + EXPECTED_COUNT + ' Keyline icon components.\n');
    }
  } finally {
    cleanup();
  }
}

try {
  main();
} catch (error) {
  process.stderr.write((error && error.message ? error.message : String(error)) + '\n');
  process.exitCode = 1;
}
