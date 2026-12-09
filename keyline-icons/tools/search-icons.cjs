#!/usr/bin/env node
const fs = require('fs');
const path = require('path');

const catalogPath = path.join(__dirname, '..', 'catalog.json');
const terms = process.argv.slice(2).join(' ').trim().toLowerCase();
if (!terms) {
  process.stderr.write('Usage: node keyline-icons/tools/search-icons.cjs <keyword>\n');
  process.exit(2);
}
if (!fs.existsSync(catalogPath)) {
  process.stderr.write('Icon catalog is missing. Run keyline-icons/tools/generate-icons.cjs first.\n');
  process.exit(1);
}
const catalog = JSON.parse(fs.readFileSync(catalogPath, 'utf8'));
const matches = catalog.icons.filter((icon) => icon.name.toLowerCase().includes(terms));
if (!matches.length) {
  process.stdout.write('No icon names contain: ' + terms + '\n');
  process.exit(0);
}
for (const icon of matches.slice(0, 50)) {
  process.stdout.write(icon.name + ' — ' + icon.component + '\n');
  process.stdout.write('  Preview: ' + icon.previewUrl + ' (search for "' + icon.name + '")\n');
  process.stdout.write('  import { ' + icon.component + ' } from "' + icon.importPath + '";\n');
  process.stdout.write('  ' + icon.component + '({ iconSize: 20, iconColor: Palette.brand });\n');
}
if (matches.length > 50) {
  process.stdout.write('Showing first 50 of ' + matches.length + ' matches.\n');
}
