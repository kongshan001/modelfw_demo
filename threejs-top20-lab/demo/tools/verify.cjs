#!/usr/bin/env node
// PRISM VESSEL — Playwright acceptance, screenshots, FPS and 10s media capture.
// Usage: node tools/verify.cjs   (starts its own python static server)

const fs = require('fs');
const path = require('path');
const os = require('os');
const { spawn, execFileSync } = require('child_process');

function resolvePlaywright() {
  if (process.env.PLAYWRIGHT_MODULE) return require(process.env.PLAYWRIGHT_MODULE);
  const candidates = [
    path.join(os.homedir(), 'node_modules', 'playwright'),
    path.join(process.cwd(), 'node_modules', 'playwright'),
    path.join(__dirname, '..', 'node_modules', 'playwright'),
  ];
  for (const dir of candidates) if (fs.existsSync(dir)) return require(dir);
  throw new Error('Playwright not found; set PLAYWRIGHT_MODULE');
}
const { chromium } = resolvePlaywright();

const ROOT = path.resolve(__dirname, '..');
const SHOTS = path.join(ROOT, 'shots');
const MEDIA = path.join(ROOT, 'media');
const RAW = path.join(ROOT, 'shots', 'video-raw');
fs.mkdirSync(SHOTS, { recursive: true });
fs.mkdirSync(MEDIA, { recursive: true });
fs.mkdirSync(RAW, { recursive: true });

const PORT = Number(process.env.PORT || 8791);
const DEMO_URL = process.env.DEMO_URL || `http://127.0.0.1:${PORT}/`;
const ORIGIN = new URL(DEMO_URL).origin;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const report = {
  startedAt: new Date().toISOString(),
  url: DEMO_URL,
  loadavg: os.loadavg(),
  consoleErrors: [],
  consoleWarnings: [],
  pageErrors: [],
  externalRequests: [],
  requestFailures: [],
  screenshots: [],
  checks: {},
  perf: {},
  video: {},
  failures: [],
};

function check(name, ok, detail) {
  report.checks[name] = { ok: !!ok, detail };
  if (!ok) report.failures.push(`${name}: ${JSON.stringify(detail)}`);
  return ok;
}

function probe(file) {
  const out = execFileSync(
    'ffprobe',
    ['-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width,height,r_frame_rate',
      '-show_entries', 'format=duration', '-of', 'json', file],
    { encoding: 'utf8' }
  );
  const d = JSON.parse(out);
  return {
    width: d.streams[0]?.width,
    height: d.streams[0]?.height,
    fps: d.streams[0]?.r_frame_rate,
    duration: Number(d.format?.duration || 0),
    bytes: fs.statSync(file).size,
  };
}

async function shot(page, name) {
  const file = path.join(SHOTS, name);
  await page.screenshot({ path: file, animations: 'disabled' });
  const info = probe(file);
  report.screenshots.push({ file: path.relative(ROOT, file), ...info });
  return info;
}

function wire(page, bucket = report) {
  page.on('console', (m) => {
    if (m.type() === 'error') bucket.consoleErrors.push(m.text());
    if (m.type() === 'warning') bucket.consoleWarnings.push(m.text());
  });
  page.on('pageerror', (e) => bucket.pageErrors.push(String(e.message || e)));
  page.on('request', (req) => {
    const u = req.url();
    if (!u.startsWith(ORIGIN) && !u.startsWith('data:') && !u.startsWith('blob:')) {
      bucket.externalRequests.push(u);
    }
  });
  page.on('requestfailed', (req) => {
    bucket.requestFailures.push(`${req.url()} :: ${req.failure()?.errorText}`);
  });
}

async function measureFps(page, durationMs) {
  return page.evaluate(
    (duration) =>
      new Promise((resolve) => {
        const frames = [];
        let last = performance.now();
        const t0 = performance.now();
        function tick(now) {
          frames.push(now - last);
          last = now;
          if (now - t0 < duration) {
            requestAnimationFrame(tick);
          } else {
            const f = frames.slice(1);
            const s = f.slice().sort((a, b) => a - b);
            const avg = f.reduce((a, b) => a + b, 0) / (f.length || 1);
            resolve({
              fps: 1000 / avg,
              avgMs: avg,
              p95Ms: s[Math.floor(s.length * 0.95)] || 0,
              p99Ms: s[Math.floor(s.length * 0.99)] || 0,
              frames: f.length,
            });
          }
        }
        requestAnimationFrame(tick);
      }),
    durationMs
  );
}

async function main() {
  const server = spawn('python3', ['-m', 'http.server', String(PORT), '--bind', '127.0.0.1', '--directory', ROOT], {
    stdio: 'ignore',
  });
  for (let i = 0; i < 60; i++) {
    try {
      if ((await fetch(DEMO_URL)).ok) break;
    } catch {}
    await sleep(200);
  }

  let browser;
  let ctx;
  try {
    // ---------- headful acceptance / performance / screenshots ----------
    browser = await chromium.launch({
      headless: false,
      args: ['--use-angle=gl', '--ignore-gpu-blocklist', '--enable-webgl'],
    });
    ctx = await browser.newContext({ viewport: { width: 1280, height: 720 }, deviceScaleFactor: 1 });
    const page = await ctx.newPage();
    wire(page);
    await page.goto(DEMO_URL, { waitUntil: 'domcontentloaded' });
    await page.waitForFunction(() => window.__prism && window.__prism.ready === true, null, { timeout: 30000 });
    await sleep(1200);

    let state = await page.evaluate(() => window.__prism.state());
    const gpu = await page.evaluate(() => {
      const gl = document.getElementById('scene').getContext('webgl2');
      const ext = gl.getExtension('WEBGL_debug_renderer_info');
      return {
        vendor: ext ? gl.getParameter(ext.UNMASKED_VENDOR_WEBGL) : null,
        renderer: ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER),
        version: gl.getParameter(gl.VERSION),
      };
    });
    report.gpu = gpu;
    check('webgl2', /WebGL 2/.test(state.renderer || ''), state.renderer);
    check('hardwareGpu', !/SwiftShader|llvmpipe/i.test(gpu.renderer || ''), gpu);
    check('programs', state.programs >= 4, state.programs);
    check('canvas1280x720', await page.evaluate(() => window.innerWidth === 1280 && window.innerHeight === 720), {});

    // deterministic preset for the evidence run
    await page.evaluate(() => {
      window.__prism.setParams({ adaptive: false });
      window.__prism.setQuality('high');
      window.__prism.setPalette(0);
      window.__prism.setCamera({ az: 0.08, polar: 1.50, radius: 4.3 });
    });
    await sleep(1000);

    const perfHigh = await measureFps(page, 4000);
    state = await page.evaluate(() => window.__prism.state());
    report.perf.high = { ...perfHigh, state: { scale: state.scale, steps: state.steps, drawCalls: state.drawCalls } };
    check('fpsHigh', perfHigh.fps >= 30 && perfHigh.p95Ms <= 33.34, report.perf.high);

    await page.evaluate(() => window.__prism.setQuality('medium'));
    await sleep(900);
    const perfMedium = await measureFps(page, 4000);
    state = await page.evaluate(() => window.__prism.state());
    report.perf.medium = { ...perfMedium, state: { scale: state.scale, steps: state.steps, drawCalls: state.drawCalls } };
    check('fpsMedium', perfMedium.fps >= 30 && perfMedium.p95Ms <= 33.34, report.perf.medium);

    // ---------- interaction checks ----------
    const camBefore = (await page.evaluate(() => window.__prism.state())).camera;
    await page.mouse.move(640, 360);
    await page.mouse.down();
    await page.mouse.move(880, 360, { steps: 12 });
    await page.mouse.up();
    await sleep(250);
    const camAfter = (await page.evaluate(() => window.__prism.state())).camera;
    check('dragOrbit', Math.abs(camAfter.az - camBefore.az) > 0.3, { before: camBefore.az, after: camAfter.az });

    const radiusBefore = camAfter.radius;
    await page.mouse.wheel(0, 260);
    await sleep(200);
    const radiusAfter = (await page.evaluate(() => window.__prism.state())).camera.radius;
    check('wheelZoom', radiusAfter > radiusBefore * 1.05, { before: radiusBefore, after: radiusAfter });

    await page.evaluate(() => window.__prism.setPointer(0.12, 0.08, true));
    await sleep(350);
    const ptr = (await page.evaluate(() => window.__prism.state())).pointer;
    check('pointerVortex', ptr.strength > 0.5, ptr);

    await page.evaluate(() => window.__prism.reset());
    await page.evaluate(() => window.__prism.setParams({ adaptive: false }));
    await page.evaluate(() => window.__prism.setQuality('high'));
    await page.keyboard.press('Space');
    await sleep(250);
    const paused1 = await page.evaluate(() => window.__prism.state());
    await sleep(500);
    const paused2 = await page.evaluate(() => window.__prism.state());
    check('pauseFreezesTime', paused1.paused && Math.abs(paused2.time - paused1.time) < 0.02, {
      paused: paused1.paused,
      t1: paused1.time,
      t2: paused2.time,
    });
    await page.keyboard.press('Space');
    await sleep(300);
    const running = await page.evaluate(() => window.__prism.state());
    check('resumeAdvancesTime', !running.paused && running.time > paused2.time + 0.15, running.time);

    await page.click('[data-palette="1"]');
    await sleep(250);
    const pal1 = await page.evaluate(() => window.__prism.state().palette);
    await page.click('[data-palette="2"]');
    await sleep(250);
    const pal2 = await page.evaluate(() => window.__prism.state().palette);
    check('paletteButtons', pal1 === 1 && pal2 === 2, { pal1, pal2 });

    // ---------- screenshots (1280x720) ----------
    await page.evaluate(() => {
      window.__prism.reset();
      window.__prism.setParams({ adaptive: false });
      window.__prism.setQuality('high');
      window.__prism.setPalette(0);
      window.__prism.setCamera({ az: 0.08, polar: 1.50, radius: 4.3 });
      window.__prism.setPointer(0.2, 0.05, false);
      window.__prism.hideHud(true);
    });
    await sleep(900);
    await shot(page, '01_hero_1280x720.png');

    await page.evaluate(() => window.__prism.setPalette(1));
    await sleep(700);
    await shot(page, '02_glacier_1280x720.png');

    await page.evaluate(() => window.__prism.setPalette(2));
    await sleep(700);
    await shot(page, '03_ember_1280x720.png');

    await page.evaluate(() => {
      window.__prism.setPalette(0);
      window.__prism.setCamera({ az: 0.62, polar: 1.44, radius: 4.2 });
    });
    await sleep(700);
    await shot(page, '04_side_1280x720.png');

    await page.evaluate(() => window.__prism.setCamera({ az: 0.12, polar: 1.26, radius: 4.1 }));
    await sleep(700);
    await shot(page, '05_high_angle_1280x720.png');

    await page.evaluate(() => {
      window.__prism.setCamera({ az: 0.08, polar: 1.50, radius: 4.3 });
      window.__prism.setPointer(-0.12, 0.12, true);
    });
    await sleep(350);
    await shot(page, '06_pointer_vortex_1280x720.png');
    await page.evaluate(() => window.__prism.setPointer(0.2, 0.05, false));

    await page.evaluate(() => {
      window.__prism.hideHud(false);
      window.__prism.setCamera({ az: 0.08, polar: 1.50, radius: 4.3 });
    });
    await sleep(500);
    await shot(page, '07_ui_1280x720.png');

    // portrait layout evidence
    const mob = await browser.newContext({ viewport: { width: 720, height: 1280 }, deviceScaleFactor: 1 });
    const mp = await mob.newPage();
    wire(mp);
    await mp.goto(DEMO_URL, { waitUntil: 'domcontentloaded' });
    await mp.waitForFunction(() => window.__prism && window.__prism.ready === true, null, { timeout: 30000 });
    await sleep(900);
    await mp.evaluate(() => {
      window.__prism.setParams({ adaptive: false });
      window.__prism.setQuality('medium');
    });
    await sleep(500);
    await shot(mp, '08_portrait_720x1280.png');
    await mob.close();

    check('screenshots6', report.screenshots.filter((s) => s.width === 1280 && s.height === 720).length >= 6, report.screenshots.length);
    check('console', report.consoleErrors.length === 0 && report.pageErrors.length === 0, {
      errors: report.consoleErrors,
      pageErrors: report.pageErrors,
    });
    check('consoleWarnings', report.consoleWarnings.length === 0, report.consoleWarnings);
    check('externalRequests', report.externalRequests.length === 0, report.externalRequests);
    check('requestFailures', report.requestFailures.length === 0, report.requestFailures);

    await ctx.close();

    // ---------- uncapped headroom ----------
    let uncapped = null;
    try {
      const ub = await chromium.launch({
        headless: false,
        args: ['--use-angle=gl', '--ignore-gpu-blocklist', '--enable-webgl', '--disable-frame-rate-limit', '--disable-gpu-vsync'],
      });
      const uc = await ub.newContext({ viewport: { width: 1280, height: 720 }, deviceScaleFactor: 1 });
      const up = await uc.newPage();
      wire(up, report);
      await up.goto(DEMO_URL, { waitUntil: 'domcontentloaded' });
      await up.waitForFunction(() => window.__prism && window.__prism.ready === true, null, { timeout: 30000 });
      await up.evaluate(() => {
        window.__prism.setParams({ adaptive: false });
        window.__prism.setQuality('medium');
      });
      await sleep(1000);
      uncapped = await measureFps(up, 3500);
      report.perf.uncappedMedium = uncapped;
      await ub.close();
    } catch (e) {
      report.perf.uncappedMedium = { error: String(e.message || e) };
    }

    // ---------- 10s video + GIF ----------
    const showStart = Date.now();
    const vb = await chromium.launch({
      headless: false,
      args: ['--use-angle=gl', '--ignore-gpu-blocklist', '--enable-webgl'],
    });
    const vc = await vb.newContext({
      viewport: { width: 1280, height: 720 },
      deviceScaleFactor: 1,
      recordVideo: { dir: RAW, size: { width: 1280, height: 720 } },
    });
    const vp = await vc.newPage();
    wire(vp, report);
    await vp.goto(DEMO_URL, { waitUntil: 'domcontentloaded' });
    await vp.waitForFunction(() => window.__prism && window.__prism.ready === true, null, { timeout: 30000 });
    await vp.evaluate(() => {
      window.__prism.setParams({ adaptive: false });
      window.__prism.setQuality('high');
      window.__prism.setPalette(0);
      window.__prism.setCamera({ az: 0.08, polar: 1.50, radius: 4.3 });
      window.__prism.hideHud(true);
    });
    await sleep(1300);

    // slow orbit + travelling pointer vortex, all inside the page
    await vp.evaluate(() => {
      window.__prism.hideHud(true);
      const t0 = performance.now();
      window.__showAnim = requestAnimationFrame(function loop() {
        const t = (performance.now() - t0) / 1000;
        window.__prism.setCamera({ az: 0.08 + Math.sin(t * 0.55) * 0.38, polar: 1.48 + Math.sin(t * 0.3) * 0.03, radius: 4.3 });
        window.__prism.setPointer(Math.sin(t * 0.9) * 0.42, Math.cos(t * 0.7) * 0.22, true);
        window.__showAnim = requestAnimationFrame(loop);
      });
    });
    await sleep(2000);
    await vp.evaluate(() => window.__prism.setPalette(1));
    await sleep(2200);
    await vp.evaluate(() => window.__prism.setPalette(2));
    await sleep(2200);
    await vp.evaluate(() => {
      window.__prism.setPalette(0);
      window.__prism.hideHud(false);
      window.__prism.setCamera({ az: 0.08, polar: 1.50, radius: 4.3 });
      window.__prism.setPointer(0.2, 0.05, false);
      cancelAnimationFrame(window.__showAnim);
    });
    await sleep(2600);
    const vstate = await vp.evaluate(() => window.__prism.state());
    const video = vp.video();
    await vc.close();
    await vb.close();
    const raw = await video.path();
    const rawInfo = probe(raw);
    const duration = rawInfo.duration;
    const trim = Math.max(0, duration - 10.6);
    const mp4 = path.join(MEDIA, 'prism-vessel-10s.mp4');
    const gif = path.join(MEDIA, 'prism-vessel-7s.gif');
    execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-ss', String(trim), '-i', raw, '-t', '10',
      '-vf', 'scale=1280:-2', '-c:v', 'libx264', '-preset', 'medium', '-crf', '20',
      '-pix_fmt', 'yuv420p', '-movflags', '+faststart', mp4]);
    execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-ss', String(trim), '-i', raw, '-t', '7',
      '-vf', 'fps=12,scale=720:-1:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=112[p];[s1][p]paletteuse=dither=bayer',
      gif]);
    const mp4Info = probe(mp4);
    const gifInfo = probe(gif);
    report.video = {
      raw: path.relative(ROOT, raw),
      rawDuration: duration,
      trimFrom: trim,
      mp4: { file: path.relative(ROOT, mp4), ...mp4Info },
      gif: { file: path.relative(ROOT, gif), ...gifInfo },
      stateAtEnd: { fps: vstate.fps, scale: vstate.scale, palette: vstate.paletteName },
      note: 'Playwright recordVideo adds overhead; FPS here is not a performance result.',
      wallSeconds: (Date.now() - showStart) / 1000,
    };
    check('videoMp4', mp4Info.width === 1280 && mp4Info.height === 720 && Math.abs(mp4Info.duration - 10) < 0.6, mp4Info);
    check('videoGif', gifInfo.width === 720 && Math.abs(gifInfo.duration - 7) < 0.6 && gifInfo.bytes <= 8 * 1024 * 1024, gifInfo);

    report.perf.finalLoadavg = os.loadavg();
  } finally {
    if (browser) await browser.close().catch(() => {});
    server.kill('SIGTERM');
  }

  report.finishedAt = new Date().toISOString();
  report.pass = report.failures.length === 0;
  fs.writeFileSync(path.join(SHOTS, 'verify-report.json'), JSON.stringify(report, null, 2));
  console.log(JSON.stringify({
    pass: report.pass,
    failures: report.failures,
    perf: report.perf,
    screenshots: report.screenshots.map((s) => `${s.file} ${s.width || '?'}x${s.height || '?'}`),
    video: report.video,
    consoleErrors: report.consoleErrors,
    consoleWarnings: report.consoleWarnings,
    pageErrors: report.pageErrors,
    externalRequests: report.externalRequests,
  }, null, 2));
  process.exit(report.pass ? 0 : 1);
}

main().catch((e) => {
  console.error(e);
  process.exit(2);
});
