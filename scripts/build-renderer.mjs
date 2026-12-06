import { build } from 'esbuild';
import { readFile, writeFile, readdir } from 'node:fs/promises';
const root = new URL('../', import.meta.url);
const output = new URL('macos/Sources/ClipboardPinViewer/Resources/math/', root);
await build({ entryPoints: [new URL('renderer/pin.js', root).pathname],
  outfile: new URL('pin.js', output).pathname, bundle: true, minify: true,
  format: 'iife', platform: 'browser', target: ['safari16', 'chrome110'], legalComments: 'eof' });
const css = await readFile(new URL('node_modules/highlight.js/styles/github-dark.css', root));
await writeFile(new URL('highlight.css', output), css);
const lock = JSON.parse(await readFile(new URL('package-lock.json', root), 'utf8'));
const notices = ['Third-party notices for the offline renderer.\nIcons: copy/code from Shale web/src/lib/materialIcons.ts, Google Material Symbols Rounded (Apache-2.0).\n'];
for (const [location, metadata] of Object.entries(lock.packages)) {
  if (!location || metadata.dev) continue;
  const directory = new URL(location + '/', root);
  const names = await readdir(directory);
  const license = names.find(name => /^licen[cs]e(?:[.-].*)?$/i.test(name));
  notices.push(`\n${location} ${metadata.version} (${metadata.license || 'see package'})\n`);
  if (license) notices.push(await readFile(new URL(license, directory), 'utf8'));
}
await writeFile(new URL('THIRD-PARTY-NOTICES.txt', output), notices.join('\n'));
