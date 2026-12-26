import { access } from 'node:fs/promises';
import { cp, mkdir, rm } from 'node:fs/promises';
import { build } from 'esbuild';
import { syncBranding } from './sync-branding.js';

try {
  await access('branding/mobile/assets/dytava/design_tokens.json');
  await syncBranding(['web']);
} catch {
  // Legacy branding vault is absent; use the synced Figma 2026 assets already in web/.
}

await rm('dist', { recursive: true, force: true });
await mkdir('dist', { recursive: true });

const staticEntries = [
  'index.html',
  'report.html',
  'merged-report.html',
  'privacy.html',
  'help.html',
  'manifest.json',
  'favicon.png',
  'favicon-16x16.png',
  'favicon-32x32.png',
  'apple-touch-icon.png',
  'icon-192.png',
  'icon-512.png',
  'css',
  'assets',
  '_headers',
  '_redirects'
];

for (const entry of staticEntries) {
  try {
    await access(`web/${entry}`);
    await cp(`web/${entry}`, `dist/${entry}`, { recursive: true });
  } catch {
    // Optional static entry not present.
  }
}

await build({
  entryPoints: [
    'web/js/app.js',
    'web/js/compare-worker.js',
    'web/js/report-viewer.js'
  ],
  outdir: 'dist/js',
  bundle: true,
  minify: true,
  splitting: true,
  format: 'esm',
  target: ['es2022'],
  chunkNames: 'chunks/[name]-[hash]'
});

console.log('Static frontend built to dist/.');
