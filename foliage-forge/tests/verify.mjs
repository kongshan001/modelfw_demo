#!/usr/bin/env node
// End-to-end verification for Foliage Forge.
// Usage:
//   node tests/verify.mjs
//   PLAYWRIGHT_MODULE=/path/to/playwright/index.mjs node tests/verify.mjs
//
// Requires: python3 (static server), ffmpeg/ffprobe, Playwright + Chromium.
// The script never uploads anything; it writes media/ and validation/.

import fs from 'node:fs';
import path from 'node:path';
import { spawn, execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const MEDIA = path.join(ROOT, 'media');
const VALIDATION = path.join(ROOT, 'validation');
const RAW_VIDEO = path.join(VALIDATION, 'video-raw');
const SHOTS = path.join(VALIDATION, 'shots');
const PORT = 8722;
const URL = `http://127.0.0.1:${PORT}/index.html`;

fs.mkdirSync(MEDIA, { recursive: true });
fs.mkdirSync(VALIDATION, { recursive: true });
fs.mkdirSync(RAW_VIDEO, { recursive: true });
fs.mkdirSync(SHOTS, { recursive: true });

const report = {
  startedAt: new Date().toISOString(),
  url: URL,
  checks: [],
  failures: [],
  consoleErrors: [],
  consoleWarnings: [],
  gpu: null,
  fps: {},
  exports: {},
  screenshots: [],
  video: {},
};

function check(name, ok, detail = '') {
  report.checks.push({ name, ok: !!ok, detail });
  if (!ok) report.failures.push(`${name}${detail ? ` — ${detail}` : ''}`);
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail ? `  (${detail})` : ''}`);
}

function recordConsole(page, label) {
  page.on('console', (msg) => {
    const type = msg.type();
    const text = msg.text();
    if (type === 'error') report.consoleErrors.push(`[${label}] ${text}`);
    else if (type === 'warning') report.consoleWarnings.push(`[${label}] ${text}`);
  });
  page.on('pageerror', (err) => {
    report.consoleErrors.push(`[${label}] pageerror: ${err.message}`);
  });
}

async function waitServer() {
  for (let i = 0; i < 50; i++) {
    try {
      const res = await fetch(URL, { method: 'GET' });
      if (res.ok) return;
    } catch {
      // retry
    }
    await new Promise((r) => setTimeout(r, 200));
  }
  throw new Error('static server did not start');
}

async function waitReady(page) {
  await page.waitForFunction(() => window.__foliage && window.__foliage.ready === true, null, { timeout: 25000 });
  await page.waitForTimeout(700);
}

async function state(page) {
  return page.evaluate(() => window.__foliage.getState());
}

async function inspectGLB(file) {
  const buf = fs.readFileSync(file);
  if (buf.toString('ascii', 0, 4) !== 'glTF') throw new Error('bad magic');
  const version = buf.readUInt32LE(4);
  const total = buf.readUInt32LE(8);
  const jsonLen = buf.readUInt32LE(12);
  const json = JSON.parse(buf.toString('utf8', 20, 20 + jsonLen).trim());
  let tris = 0;
  let prims = 0;
  for (const mesh of json.meshes || []) {
    for (const p of mesh.primitives || []) {
      prims++;
      const count = p.indices != null ? json.accessors[p.indices].count : json.accessors[p.attributes.POSITION].count;
      tris += count / 3;
    }
  }
  return {
    file: path.basename(file),
    bytes: buf.length,
    version,
    total,
    nodes: (json.nodes || []).map((n) => n.name),
    meshCount: (json.meshes || []).length,
    primitives: prims,
    triangles: Math.round(tris),
    materials: (json.materials || []).map((m) => m.name),
    images: (json.images || []).length,
    textures: (json.textures || []).length,
    doubleSided: (json.materials || []).filter((m) => m.doubleSided).map((m) => m.name),
  };
}

async function screenshot(page, name) {
  const file = path.join(SHOTS, name);
  await page.screenshot({ path: file, timeout: 90000 });
  const bytes = fs.statSync(file).size;
  report.screenshots.push({ file: `shots/${path.basename(file)}`, bytes });
  check(`screenshot ${name}`, bytes > 10000, `${bytes} bytes`);
}

async function setPlant(page, type, preset = 0, { wait = 700 } = {}) {
  await page.evaluate(([t, p]) => {
    window.__foliage.setType(t);
    window.__foliage.setPreset(p);
    window.__foliage.setAutoRotate(false);
    window.__foliage.setAutoLod(false);
    window.__foliage.setLod(0);
    window.__foliage.setOutline(true);
  }, [type, preset]);
  await page.waitForTimeout(wait);
  await page.evaluate(() => {
    const panel = document.querySelector('.panel');
    if (panel) panel.scrollTop = 0;
    window.__foliage.fitView();
  });
}

async function frameSamples(page, count = 5) {
  const samples = [];
  for (let i = 0; i < count; i++) {
    await page.waitForTimeout(600);
    const s = await state(page);
    samples.push(s.fps);
  }
  const valid = samples.filter((v) => Number.isFinite(v) && v > 0);
  const mean = valid.reduce((a, b) => a + b, 0) / Math.max(1, valid.length);
  return { samples, mean: Math.round(mean * 10) / 10, min: Math.min(...valid), max: Math.max(...valid) };
}

let server;
let browser;
let failed = false;

try {
  // ------------------------------------------------------------------ server
  server = spawn(
    'python3',
    ['-m', 'http.server', String(PORT), '--bind', '127.0.0.1', '--directory', ROOT],
    { stdio: 'ignore' }
  );
  await waitServer();

  const pwModule = process.env.PLAYWRIGHT_MODULE || 'playwright';
  const { chromium } = await import(pwModule);
  browser = await chromium.launch({ headless: true, channel: 'chromium' });

  // ---------------------------------------------------------------- desktop
  const context = await browser.newContext({
    viewport: { width: 1920, height: 1080 },
    deviceScaleFactor: 1,
    acceptDownloads: true,
  });
  const page = await context.newPage();
  recordConsole(page, 'desktop');
  await page.goto(URL, { waitUntil: 'domcontentloaded' });
  await waitReady(page);

  report.gpu = await page.evaluate(() => window.__foliage.getRenderer());
  const webgl2 = await page.evaluate(() => !!document.querySelector('canvas').getContext('webgl2'));
  check('WebGL2 context available', webgl2, JSON.stringify(report.gpu));

  let initial = await state(page);
  check('initial tree generated', initial.type === 'tree' && initial.stats.triangles > 1000, `${initial.stats.triangles} tris`);
  check('initial gallery entry', initial.galleryCount >= 1, String(initial.galleryCount));
  check('initial height normalized', Math.abs(initial.bounds.height - 2.9) < 0.08, `${initial.bounds.height} m`);

  // categories + 3 presets each
  const categories = ['tree', 'bamboo', 'bush', 'rock'];
  for (const type of categories) {
    await page.evaluate((t) => window.__foliage.setType(t), type);
    await page.waitForTimeout(600);
    for (let i = 0; i < 3; i++) {
      await page.evaluate((idx) => window.__foliage.setPreset(idx), i);
      await page.waitForTimeout(550);
      const s = await state(page);
      check(
        `preset ${type}[${i}] ${s.presetName}`,
        s.type === type && s.stats.triangles > 200 && s.galleryCount > 0,
        `${s.stats.triangles} tris, h=${s.bounds.height}`
      );
      if (i === 0) report.exports[`preset_${type}`] = { seed: s.seed, triangles: s.stats.triangles, height: s.bounds.height };
    }
  }

  // real-time parameter changes through the actual DOM controls
  await setPlant(page, 'tree', 0);
  const beforeParams = await state(page);
  await page.evaluate(() => {
    const height = document.getElementById('param-height');
    height.value = '3.6';
    height.dispatchEvent(new Event('input', { bubbles: true }));
  });
  await page.waitForTimeout(900);
  const afterHeight = await state(page);
  check(
    'UI height slider rebuilds geometry',
    Math.abs(afterHeight.params.height - 3.6) < 0.001 && Math.abs(afterHeight.bounds.height - 3.6) < 0.08,
    `param=${afterHeight.params.height}, bounds=${afterHeight.bounds.height}`
  );
  await page.evaluate(() => {
    const density = document.getElementById('param-leafDensity');
    density.value = '0.18';
    density.dispatchEvent(new Event('input', { bubbles: true }));
  });
  await page.waitForTimeout(900);
  const afterDensity = await state(page);
  check('leaf density reduces triangles', afterDensity.stats.triangles < beforeParams.stats.triangles, `${beforeParams.stats.triangles} → ${afterDensity.stats.triangles}`);
  await page.evaluate(() => {
    const color = document.getElementById('param-leafColor');
    color.value = '#c46f4a';
    color.dispatchEvent(new Event('input', { bubbles: true }));
    const wind = document.getElementById('param-wind');
    wind.value = '1';
    wind.dispatchEvent(new Event('input', { bubbles: true }));
  });
  await page.waitForTimeout(1000);
  const afterColor = await state(page);
  check('leaf color + wind inputs applied', afterColor.params.leafColor === '#c46f4a' && afterColor.params.wind === 1, JSON.stringify({ leafColor: afterColor.params.leafColor, wind: afterColor.params.wind }));

  // randomize + generate
  const seedBefore = (await state(page)).seed;
  await page.click('#btnRandom');
  await page.waitForTimeout(900);
  const randomized = await state(page);
  check('randomize changes seed and regenerates', randomized.seed !== seedBefore && randomized.stats.triangles > 100, `seed ${seedBefore} → ${randomized.seed}`);
  const galleryBeforeGenerate = randomized.galleryCount;
  await page.click('#btnGenerate');
  await page.waitForTimeout(700);
  const generated = await state(page);
  check('generate button works', generated.galleryCount >= galleryBeforeGenerate && generated.stats.triangles > 100, `${generated.stats.triangles} tris`);

  // LOD
  await setPlant(page, 'tree', 0);
  await page.evaluate(() => window.__foliage.setLod(0));
  await page.waitForTimeout(500);
  const lod0 = await state(page);
  await page.evaluate(() => window.__foliage.setLod(1));
  await page.waitForTimeout(500);
  const lod1 = await state(page);
  await page.evaluate(() => window.__foliage.setLod(2));
  await page.waitForTimeout(500);
  const lod2 = await state(page);
  check(
    'LOD0 > LOD1 > LOD2 triangles',
    lod0.stats.triangles > lod1.stats.triangles && lod1.stats.triangles > lod2.stats.triangles,
    `${lod0.stats.triangles} / ${lod1.stats.triangles} / ${lod2.stats.triangles}`
  );
  await page.evaluate(() => window.__foliage.setLod(0));
  await page.waitForTimeout(400);

  // outline + auto LOD
  await page.evaluate(() => window.__foliage.setOutline(false));
  await page.waitForTimeout(300);
  check('outline toggle off', (await state(page)).outline === false);
  await page.evaluate(() => window.__foliage.setOutline(true));
  await page.evaluate(() => window.__foliage.setAutoLod(true));
  await page.evaluate(() => window.__foliage.setCamera(0.62, 0.25, 22));
  await page.waitForTimeout(900);
  const auto = await state(page);
  check('auto LOD switches when camera far', auto.lod >= 1, `LOD${auto.lod}`);
  await page.evaluate(() => {
    window.__foliage.setAutoLod(false);
    window.__foliage.setLod(0);
  });
  await page.waitForTimeout(500);

  // gallery restore
  const galleryBefore = await page.evaluate(() => window.__foliage.getGallery());
  check('gallery holds generated entries', galleryBefore.length >= 3, `${galleryBefore.length} entries`);
  const thumbs = await page.locator('.thumb').count();
  check('gallery renders thumbnails', thumbs >= 1, `${thumbs} thumbs`);

  // ------------------------------------------------------------- GLB exports
  await setPlant(page, 'tree', 0, { wait: 900 });
  for (const mode of ['merged', 'parts']) {
    const file = path.join(VALIDATION, `playwright-tree-${mode}.glb`);
    const [download, meta] = await Promise.all([
      page.waitForEvent('download', { timeout: 30000 }),
      page.evaluate((m) => window.__foliage.exportGLB(m), mode),
    ]);
    await download.saveAs(file);
    const info = await inspectGLB(file);
    report.exports[mode] = { ...info, meta };
    check(`GLB ${mode} downloads`, fs.statSync(file).size > 4096, `${info.bytes} bytes, ${info.triangles} tris`);
    check(`GLB ${mode} has materials + double-sided leaves`, info.materials.length >= 3 && info.doubleSided.length >= 1, info.materials.join(','));
    check(`GLB ${mode} no external textures`, info.images === 0 && info.textures === 0);
  }
  const partsInfo = await inspectGLB(path.join(VALIDATION, 'playwright-tree-parts.glb'));
  const mergedInfo = await inspectGLB(path.join(VALIDATION, 'playwright-tree-merged.glb'));
  check('merged vs parts node counts', mergedInfo.nodes.length < partsInfo.nodes.length, `merged=${mergedInfo.nodes.length}, parts=${partsInfo.nodes.length}`);

  const jsonDownload = page.waitForEvent('download', { timeout: 15000 });
  await page.click('#btnJson');
  const jsonDl = await jsonDownload;
  const jsonFile = path.join(VALIDATION, 'playwright-seed.json');
  await jsonDl.saveAs(jsonFile);
  const json = JSON.parse(fs.readFileSync(jsonFile, 'utf8'));
  check('JSON + seed downloads', json.seed === (await state(page)).seed && json.params && json.type === 'tree', `seed=${json.seed}`);
  report.exports.json = { file: path.basename(jsonFile), bytes: fs.statSync(jsonFile).size, seed: json.seed };

  // --------------------------------------------------------- desktop stills
  const stills = [
    ['tree', 'foliage-forge-tree-1920x1080.png'],
    ['bamboo', 'foliage-forge-bamboo-1920x1080.png'],
    ['bush', 'foliage-forge-bush-1920x1080.png'],
    ['rock', 'foliage-forge-rock-1920x1080.png'],
  ];
  for (const [type, file] of stills) {
    await setPlant(page, type, 0, { wait: 900 });
    await page.waitForTimeout(2300); // let the preset toast disappear
    await screenshot(page, file);
  }

  // --------------------------------------------------------------- portrait
  const portraitContext = await browser.newContext({
    viewport: { width: 1080, height: 1920 },
    deviceScaleFactor: 1,
  });
  const portrait = await portraitContext.newPage();
  recordConsole(portrait, 'portrait');
  await portrait.goto(URL, { waitUntil: 'domcontentloaded' });
  await waitReady(portrait);
  await setPlant(portrait, 'bush', 0, { wait: 800 });
  await portrait.waitForTimeout(2300);
  const portraitLayout = await portrait.evaluate(() => ({
    aspect: window.matchMedia('(max-aspect-ratio: 1/1)').matches,
    stageWidth: document.querySelector('.stage').getBoundingClientRect().width,
    appWidth: document.querySelector('#app').getBoundingClientRect().width,
  }));
  check('portrait responsive layout', portraitLayout.aspect && Math.round(portraitLayout.stageWidth) === 1080, JSON.stringify(portraitLayout));
  await screenshot(portrait, 'foliage-forge-portrait-bush-1080x1920.png');
  await portrait.evaluate(() => window.scrollTo(0, document.body.scrollHeight));
  await portrait.waitForTimeout(500);
  await screenshot(portrait, 'foliage-forge-portrait-panel-1080x1920.png');
  await portraitContext.close();

  // -------------------------------------------------------------------- FPS
  await page.setViewportSize({ width: 1920, height: 1080 });
  await page.waitForTimeout(400);
  await setPlant(page, 'tree', 0, { wait: 700 });
  await page.evaluate(() => window.__foliage.setOutline(true));
  await page.waitForTimeout(700);
  report.fps.desktop1920_outline = await frameSamples(page, 6);
  await page.evaluate(() => window.__foliage.setOutline(false));
  await page.waitForTimeout(500);
  report.fps.desktop1920_noOutline = await frameSamples(page, 4);
  await page.evaluate(() => window.__foliage.setOutline(true));
  await page.setViewportSize({ width: 1280, height: 720 });
  await page.waitForTimeout(700);
  report.fps.desktop1280_outline = await frameSamples(page, 6);
  const fpsState = await state(page);
  report.fps.renderInfo = fpsState.renderInfo;
  report.fps.rebuildMs = fpsState.rebuildMs;
  report.fps.note = 'Headless Chromium (channel chromium) on the host GPU; real desktop Chrome may differ.';
  check('FPS recorded at 1920×1080', report.fps.desktop1920_outline.mean > 0, `${report.fps.desktop1920_outline.mean} fps`);
  check('FPS recorded at 1280×720', report.fps.desktop1280_outline.mean > 0, `${report.fps.desktop1280_outline.mean} fps`);

  await context.close();

  // ------------------------------------------------------------------ video
  const videoContext = await browser.newContext({
    viewport: { width: 1280, height: 720 },
    deviceScaleFactor: 1,
    recordVideo: { dir: RAW_VIDEO, size: { width: 1280, height: 720 } },
  });
  const videoPage = await videoContext.newPage();
  await videoPage.bringToFront();
  recordConsole(videoPage, 'video');
  await videoPage.goto(URL, { waitUntil: 'domcontentloaded' });
  await waitReady(videoPage);
  await videoPage.evaluate(() => {
    window.__foliage.setType('tree');
    window.__foliage.setPreset(0);
    window.__foliage.setAutoLod(false);
    window.__foliage.setLod(0);
    window.__foliage.setOutline(true);
    window.__foliage.setAutoRotate(true);
  });
  await videoPage.waitForTimeout(3600);
  await videoPage.evaluate(() => window.__foliage.setType('bamboo'));
  await videoPage.waitForTimeout(3000);
  await videoPage.evaluate(() => window.__foliage.setType('bush'));
  await videoPage.waitForTimeout(3000);
  await videoPage.evaluate(() => window.__foliage.setType('rock'));
  await videoPage.waitForTimeout(3200);
  const video = videoPage.video();
  await videoContext.close();
  const rawVideo = await video.path();
  report.video.raw = rawVideo;
  const duration = Number(execFileSync('ffprobe', ['-v', 'error', '-show_entries', 'format=duration', '-of', 'default=nk=1:nw=1', rawVideo], { encoding: 'utf8' }).trim());
  report.video.duration = duration;
  const start = Math.max(0, Math.min(4.2, duration - 10.2));
  const mp4 = path.join(VALIDATION, 'verify-10s.mp4');
  const gif = path.join(VALIDATION, 'verify-10s.gif');
  execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-ss', String(start), '-i', rawVideo, '-t', '10', '-vf', 'scale=1280:-2', '-c:v', 'libx264', '-preset', 'medium', '-crf', '22', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', mp4]);
  execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-ss', String(start), '-i', rawVideo, '-t', '10', '-vf', 'fps=12,scale=960:-1:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=128[p];[s1][p]paletteuse=dither=bayer', gif]);
  report.video.mp4 = { file: path.basename(mp4), bytes: fs.statSync(mp4).size };
  report.video.gif = { file: path.basename(gif), bytes: fs.statSync(gif).size };
  check('10s MP4 created', report.video.mp4.bytes > 100000, `${report.video.mp4.bytes} bytes`);
  check('10s GIF created', report.video.gif.bytes > 100000, `${report.video.gif.bytes} bytes`);
  report.video.note = 'Automated headless evidence video; the deliverable media/ video is captured headful by tests/capture-video.mjs.';

  // copy the Godot still into the main media folder for delivery
  const godotShot = path.join(ROOT, 'godot-preview', 'media', 'godot-showcase-1280x720.png');
  if (fs.existsSync(godotShot)) {
    fs.copyFileSync(godotShot, path.join(MEDIA, 'godot-showcase-1280x720.png'));
    report.screenshots.push({ file: 'godot-showcase-1280x720.png', bytes: fs.statSync(godotShot).size });
  }

} catch (err) {
  failed = true;
  report.error = err.stack || String(err);
  console.error('FATAL', err);
} finally {
  try { if (browser) await browser.close(); } catch {}
  try { if (server) server.kill('SIGTERM'); } catch {}
}

if (report.consoleErrors.length > 0) {
  failed = true;
  report.failures.push(`console errors: ${report.consoleErrors.length}`);
}
if (report.failures.length > 0) failed = true;
report.passed = !failed;
report.finishedAt = new Date().toISOString();
fs.writeFileSync(path.join(VALIDATION, 'web-check.json'), JSON.stringify(report, null, 2));
fs.writeFileSync(path.join(VALIDATION, 'fps.json'), JSON.stringify(report.fps, null, 2));

console.log('\n================ SUMMARY ================');
console.log(`checks: ${report.checks.length}, failures: ${report.failures.length}, console errors: ${report.consoleErrors.length}`);
console.log(`GPU: ${JSON.stringify(report.gpu)}`);
console.log(`FPS: ${JSON.stringify(report.fps, null, 1)}`);
console.log(`screenshots: ${report.screenshots.length}, video: ${JSON.stringify(report.video, null, 1)}`);
if (report.failures.length) console.log('FAILURES:\n' + report.failures.join('\n'));
console.log(`RESULT ${report.passed ? 'PASS' : 'FAIL'}`);
process.exitCode = report.passed ? 0 : 1;
