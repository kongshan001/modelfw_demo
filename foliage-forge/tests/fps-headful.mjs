#!/usr/bin/env node
// Real-GPU FPS run with vsync / frame-rate cap disabled.
// Requires a desktop session and Playwright Chromium.
//   PLAYWRIGHT_MODULE=/path/to/playwright/index.mjs node tests/fps-headful.mjs
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const VALIDATION = path.join(ROOT, 'validation');
fs.mkdirSync(VALIDATION, { recursive: true });
const PORT = 8723;
const URL = `http://127.0.0.1:${PORT}/index.html`;

const server = spawn('python3', ['-m', 'http.server', String(PORT), '--bind', '127.0.0.1', '--directory', ROOT], { stdio: 'ignore' });
for (let i = 0; i < 50; i++) {
  try {
    const res = await fetch(URL);
    if (res.ok) break;
  } catch {}
  await new Promise((r) => setTimeout(r, 200));
}

const pwModule = process.env.PLAYWRIGHT_MODULE || 'playwright';
const { chromium } = await import(pwModule);
const browser = await chromium.launch({
  headless: false,
  channel: 'chromium',
  args: [
    '--disable-frame-rate-limit',
    '--disable-gpu-vsync',
    '--disable-background-timer-throttling',
    '--disable-renderer-backgrounding',
  ],
});

const report = {
  measuredAt: new Date().toISOString(),
  note: 'Headful Chromium, --disable-frame-rate-limit --disable-gpu-vsync. FPS is calculated from rAF in-app.',
  runs: {},
  gpu: null,
};

try {
  for (const [label, width, height] of [['1280x720', 1280, 720], ['1920x1080', 1920, 1080]]) {
    const context = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: 1 });
    const page = await context.newPage();
    await page.goto(URL, { waitUntil: 'domcontentloaded' });
    await page.waitForFunction(() => window.__foliage?.ready === true, null, { timeout: 25000 });
    if (!report.gpu) report.gpu = await page.evaluate(() => window.__foliage.getRenderer());
    await page.evaluate(() => {
      window.__foliage.setType('tree');
      window.__foliage.setPreset(0);
      window.__foliage.setOutline(true);
      window.__foliage.setAutoLod(false);
      window.__foliage.setLod(0);
      window.__foliage.setAutoRotate(false);
    });
    await page.waitForTimeout(1600);
    const samples = [];
    for (let i = 0; i < 6; i++) {
      await page.waitForTimeout(600);
      const s = await page.evaluate(() => window.__foliage.getState());
      samples.push(s.fps);
    }
    const valid = samples.filter((v) => Number.isFinite(v) && v > 0).sort((a, b) => a - b);
    const median = valid[Math.floor(valid.length / 2)];
    const mean = valid.reduce((a, b) => a + b, 0) / valid.length;
    const state = await page.evaluate(() => window.__foliage.getState());
    report.runs[label] = {
      width, height,
      samples,
      median,
      mean: Math.round(mean * 10) / 10,
      renderInfo: state.renderInfo,
      plantTriangles: state.stats.triangles,
      lod: state.lod,
      outline: state.outline,
    };
    console.log(label, 'samples', JSON.stringify(samples), 'median', median, 'mean', mean.toFixed(1));
    await context.close();
  }
} finally {
  await browser.close();
  server.kill('SIGTERM');
}

fs.writeFileSync(path.join(VALIDATION, 'fps-headful.json'), JSON.stringify(report, null, 2));
console.log('WROTE validation/fps-headful.json');
