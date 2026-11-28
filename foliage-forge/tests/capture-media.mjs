#!/usr/bin/env node
// Real-GPU (headful) still capture for the deliverable screenshots.
// PLAYWRIGHT_MODULE=/path/to/playwright/index.mjs node tests/capture-media.mjs
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const MEDIA = path.join(ROOT, 'media');
fs.mkdirSync(MEDIA, { recursive: true });
const PORT = 8724;
const URL = `http://127.0.0.1:${PORT}/index.html`;
const server = spawn('python3', ['-m', 'http.server', String(PORT), '--bind', '127.0.0.1', '--directory', ROOT], { stdio: 'ignore' });
for (let i = 0; i < 50; i++) { try { if ((await fetch(URL)).ok) break; } catch {} await new Promise(r => setTimeout(r, 200)); }
const { chromium } = await import(process.env.PLAYWRIGHT_MODULE || 'playwright');
const browser = await chromium.launch({ headless: false, channel: 'chromium' });
const results = [];
try {
  const ctx = await browser.newContext({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: 1 });
  const page = await ctx.newPage();
  await page.goto(URL, { waitUntil: 'domcontentloaded' });
  await page.waitForFunction(() => window.__foliage?.ready === true, null, { timeout: 25000 });
  for (const type of ['tree', 'bamboo', 'bush', 'rock']) {
    await page.evaluate((t) => { window.__foliage.setType(t); window.__foliage.setPreset(0); }, type);
    await page.waitForTimeout(500);
  }
  for (const [type, file] of [
    ['tree', 'foliage-forge-tree-1920x1080.png'],
    ['bamboo', 'foliage-forge-bamboo-1920x1080.png'],
    ['bush', 'foliage-forge-bush-1920x1080.png'],
    ['rock', 'foliage-forge-rock-1920x1080.png'],
  ]) {
    await page.bringToFront();
    await page.evaluate(([t]) => {
      window.__foliage.setType(t);
      window.__foliage.setPreset(0);
      window.__foliage.setAutoRotate(false);
      window.__foliage.setAutoLod(false);
      window.__foliage.setLod(0);
      window.__foliage.setOutline(true);
    }, [type]);
    await page.waitForTimeout(2700);
    await page.evaluate(() => { document.querySelector('.panel').scrollTop = 0; window.__foliage.fitView(); });
    await page.waitForTimeout(300);
    await page.screenshot({ path: path.join(MEDIA, file), timeout: 90000 });
    const st = await page.evaluate(() => window.__foliage.getState());
    results.push({ file, fps: st.fps, triangles: st.stats.triangles, size: '1920x1080' });
  }
  await ctx.close();

  const pctx = await browser.newContext({ viewport: { width: 1080, height: 1920 }, deviceScaleFactor: 1 });
  const p = await pctx.newPage();
  await p.goto(URL, { waitUntil: 'domcontentloaded' });
  await p.waitForFunction(() => window.__foliage?.ready === true, null, { timeout: 25000 });
  for (const type of ['tree', 'bamboo', 'rock', 'bush']) {
    await p.evaluate((t) => { window.__foliage.setType(t); window.__foliage.setPreset(0); }, type);
    await p.waitForTimeout(500);
  }
  await p.evaluate(() => { window.__foliage.setType('bush'); window.__foliage.setPreset(0); window.__foliage.setAutoRotate(false); });
  await p.waitForTimeout(2700);
  await p.evaluate(() => window.scrollTo(0, 0));
  await p.waitForTimeout(300);
  await p.screenshot({ path: path.join(MEDIA, 'foliage-forge-portrait-bush-1080x1920.png'), timeout: 90000 });
  const stp = await p.evaluate(() => window.__foliage.getState());
  results.push({ file: 'foliage-forge-portrait-bush-1080x1920.png', fps: stp.fps, triangles: stp.stats.triangles, size: '1080x1920' });
  await p.evaluate(() => window.scrollTo(0, document.body.scrollHeight));
  await p.waitForTimeout(500);
  await p.screenshot({ path: path.join(MEDIA, 'foliage-forge-portrait-panel-1080x1920.png'), timeout: 90000 });
  results.push({ file: 'foliage-forge-portrait-panel-1080x1920.png', fps: stp.fps, triangles: stp.stats.triangles, size: '1080x1920' });
  await pctx.close();
} finally {
  await browser.close();
  server.kill('SIGTERM');
}
fs.writeFileSync(path.join(ROOT, 'validation', 'capture-media.json'), JSON.stringify({ capturedAt: new Date().toISOString(), results }, null, 2));
console.log(JSON.stringify(results, null, 2));
