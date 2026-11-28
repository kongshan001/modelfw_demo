#!/usr/bin/env node
// Headful 10 s showcase recording (real GPU, 60 FPS HUD).
// PLAYWRIGHT_MODULE=/path/to/playwright/index.mjs node tests/capture-video.mjs
import fs from 'node:fs';
import path from 'node:path';
import { spawn, execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const MEDIA = path.join(ROOT, 'media');
const RAW = path.join(ROOT, 'validation', 'video-raw-headful');
fs.mkdirSync(MEDIA, { recursive: true });
fs.mkdirSync(RAW, { recursive: true });
const PORT = 8725;
const URL = `http://127.0.0.1:${PORT}/index.html`;
const server = spawn('python3', ['-m', 'http.server', String(PORT), '--bind', '127.0.0.1', '--directory', ROOT], { stdio: 'ignore' });
for (let i = 0; i < 50; i++) { try { if ((await fetch(URL)).ok) break; } catch {} await new Promise(r => setTimeout(r, 200)); }
const { chromium } = await import(process.env.PLAYWRIGHT_MODULE || 'playwright');
const browser = await chromium.launch({ headless: false, channel: 'chromium' });
try {
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 720 }, deviceScaleFactor: 1, recordVideo: { dir: RAW, size: { width: 1280, height: 720 } } });
  const page = await ctx.newPage();
  await page.bringToFront();
  await page.goto(URL, { waitUntil: 'domcontentloaded' });
  await page.waitForFunction(() => window.__foliage?.ready === true, null, { timeout: 25000 });
  await page.evaluate(() => {
    window.__foliage.setType('tree');
    window.__foliage.setPreset(0);
    window.__foliage.setAutoLod(false);
    window.__foliage.setLod(0);
    window.__foliage.setOutline(true);
    window.__foliage.setAutoRotate(true);
  });
  await page.waitForTimeout(4200);
  for (const type of ['bamboo', 'bush', 'rock']) {
    await page.evaluate((t) => window.__foliage.setType(t), type);
    await page.waitForTimeout(3000);
  }
  const video = page.video();
  const fps = (await page.evaluate(() => window.__foliage.getState())).fps;
  await ctx.close();
  const raw = await video.path();
  const duration = Number(execFileSync('ffprobe', ['-v','error','-show_entries','format=duration','-of','default=nk=1:nw=1',raw], { encoding:'utf8' }).trim());
  const start = Math.max(0, Math.min(4.2, duration - 10.2));
  const mp4 = path.join(MEDIA, 'foliage-forge-10s.mp4');
  const gif = path.join(MEDIA, 'foliage-forge-10s.gif');
  execFileSync('ffmpeg', ['-y','-loglevel','error','-ss',String(start),'-i',raw,'-t','10','-vf','scale=1280:-2','-c:v','libx264','-preset','medium','-crf','22','-pix_fmt','yuv420p','-movflags','+faststart',mp4]);
  execFileSync('ffmpeg', ['-y','-loglevel','error','-ss',String(start),'-i',raw,'-t','10','-vf','fps=12,scale=960:-1:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=128[p];[s1][p]paletteuse=dither=bayer',gif]);
  const out = { capturedAt: new Date().toISOString(), rawDuration: duration, start, hudFps: fps, mp4Bytes: fs.statSync(mp4).size, gifBytes: fs.statSync(gif).size };
  fs.writeFileSync(path.join(ROOT,'validation','capture-video.json'), JSON.stringify(out,null,2));
  console.log(JSON.stringify(out,null,2));
} finally {
  await browser.close();
  server.kill('SIGTERM');
}
