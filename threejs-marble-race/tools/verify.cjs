#!/usr/bin/env node
// Rolling Rush — Playwright acceptance + evidence capture.
// Usage: DEMO_URL=http://127.0.0.1:8765/ node tools/verify.cjs
const fs = require('fs');
const path = require('path');
const os = require('os');
const { execFileSync } = require('child_process');

function resolvePlaywright() {
  if (process.env.PLAYWRIGHT_MODULE) return require(process.env.PLAYWRIGHT_MODULE);
  const candidates = [
    path.join(os.homedir(), 'node_modules', 'playwright'),
    path.join(process.cwd(), 'node_modules', 'playwright'),
    path.join(__dirname, '..', 'node_modules', 'playwright'),
  ];
  for (const dir of candidates) {
    if (fs.existsSync(dir)) return require(dir);
  }
  throw new Error('Playwright not found; set PLAYWRIGHT_MODULE or npm i playwright');
}
const { chromium } = resolvePlaywright();

const ROOT = path.resolve(__dirname, '..');
const SHOTS = path.join(ROOT, 'shots');
const BASE_URL = process.env.DEMO_URL || 'http://127.0.0.1:8765/';
const ORIGIN = new URL(BASE_URL).origin;
fs.mkdirSync(SHOTS, { recursive: true });

const report = {
  startedAt: new Date().toISOString(),
  url: BASE_URL,
  loadavg: os.loadavg(),
  gpu: null,
  consoleErrors: [],
  pageErrors: [],
  externalRequests: [],
  requestFailures: [],
  screenshots: [],
  checks: {},
  fps: {},
  video: {},
  failures: [],
};

function check(name, ok, detail) {
  report.checks[name] = { ok: !!ok, detail };
  if (!ok) report.failures.push(`${name}: ${JSON.stringify(detail)}`);
}

function probe(file) {
  return execFileSync('ffprobe', ['-v', 'error', '-select_streams', 'v:0',
    '-show_entries', 'stream=width,height,r_frame_rate', '-show_entries', 'format=duration',
    '-of', 'json', file], { encoding: 'utf8' });
}

async function shot(page, name) {
  const file = path.join(SHOTS, name);
  await page.screenshot({ path: file, animations: 'disabled' });
  const dims = await page.evaluate(() => ({ w: window.innerWidth, h: window.innerHeight }));
  report.screenshots.push({ file: path.relative(ROOT, file), width: dims.w, height: dims.h });
  return file;
}

async function waitPhase(page, phase, timeout = 30000) {
  await page.waitForFunction((p) => window.__game && window.__game.state().phase === p, phase, { timeout });
}

async function measureFps(page, ms) {
  return page.evaluate((duration) => new Promise((resolve) => {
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
        const sorted = f.slice().sort((a, b) => a - b);
        const avg = f.reduce((s, x) => s + x, 0) / (f.length || 1);
        const p95 = sorted[Math.floor(sorted.length * 0.95)] || 0;
        resolve({
          fps: 1000 / avg,
          avgFrameMs: avg,
          p95FrameMs: p95,
          frames: f.length,
          steadyFps: f.length / (duration / 1000),
        });
      }
    }
    requestAnimationFrame(tick);
  }), ms);
}

async function main() {
  // Real-window frame timing. Headless Chromium throttles rAF on this CI box
  // (blank-canvas baseline is ~15 fps), so the 60 fps claim is measured headful.
  let headfulFps = null;
  try {
    const hb = await chromium.launch({
      headless: false,
      args: ['--use-angle=gl', '--ignore-gpu-blocklist', '--enable-webgl'],
    });
    const hp = await hb.newPage({ viewport: { width: 1920, height: 1080 } });
    await hp.goto(BASE_URL + '?seed=5150', { waitUntil: 'networkidle', timeout: 60000 });
    await hp.waitForFunction(() => window.__game && window.__game.state().phase === 'idle', null, { timeout: 20000 });
    await hp.evaluate(() => { window.__game.start(); window.__game.setAutopilot(true); });
    await hp.waitForTimeout(1500);
    headfulFps = await measureFps(hp, 4000);
    headfulFps.renderer = await hp.evaluate(() => window.__game.rendererInfo());
    headfulFps.loadavgAfter = os.loadavg();
    await hb.close();
  } catch (e) {
    headfulFps = { error: String(e.message || e) };
  }
  report.fps.headful1920 = headfulFps;
  check('fpsHeadfulMeasured', !!headfulFps && !headfulFps.error && headfulFps.frames > 10, headfulFps);

  const browser = await chromium.launch({
    headless: true,
    args: ['--use-angle=gl', '--ignore-gpu-blocklist', '--enable-webgl'],
  });
  const context = await browser.newContext({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: 1 });
  const page = await context.newPage();
  page.on('console', (m) => { if (m.type() === 'error') report.consoleErrors.push(m.text()); });
  page.on('pageerror', (e) => report.pageErrors.push(e.message));
  page.on('request', (r) => {
    const u = r.url();
    if (u.startsWith('data:') || u.startsWith('blob:')) return;
    if (!u.startsWith(ORIGIN)) report.externalRequests.push(u);
  });
  page.on('requestfailed', (r) => report.requestFailures.push(`${r.url()} ${r.failure() && r.failure().errorText}`));

  await page.goto(BASE_URL + '?seed=9161', { waitUntil: 'networkidle', timeout: 60000 });
  await page.waitForFunction(() => window.__game && window.__game.state().phase === 'idle', null, { timeout: 20000 });
  await page.waitForTimeout(900);
  report.gpu = await page.evaluate(() => {
    const gl = document.createElement('canvas').getContext('webgl2');
    const ext = gl && gl.getExtension('WEBGL_debug_renderer_info');
    return ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : 'n/a';
  });
  report.threeRevision = await page.evaluate(async () => {
    try {
      const href = new URL('./vendor/three.module.js', location.href).href;
      const three = await import(href);
      return three.REVISION;
    } catch (e) { return 'unknown'; }
  });
  await shot(page, '01-menu-1920.png');

  // Start via the real button.
  await page.click('#btn-start');
  await page.waitForTimeout(650);
  const countdownText = await page.locator('#countdown').textContent();
  await shot(page, '02-countdown-1920.png');
  check('countdownVisible', ['3', '2', '1', '冲!'].includes((countdownText || '').trim()), countdownText);
  await waitPhase(page, 'racing', 20000);
  await page.waitForTimeout(900);
  await shot(page, '03-race-start-1920.png');
  let state = await page.evaluate(() => window.__game.state());
  check('raceStarted', state.phase === 'racing' && state.time >= 0, { phase: state.phase, time: state.time });

  // Jump: real keyboard, then verify the marble leaves the ground.
  const beforeJump = await page.evaluate(() => window.__game.state().player);
  await page.keyboard.press('Space');
  let airborne = false;
  let peakVy = -99;
  for (let i = 0; i < 8; i++) {
    await page.waitForTimeout(90);
    const p = await page.evaluate(() => window.__game.state().player);
    if (!p.grounded) airborne = true;
    peakVy = Math.max(peakVy, p.vy);
  }
  check('jump', airborne && peakVy > 1.0, { before: beforeJump.grounded, airborne, peakVy });
  await page.waitForTimeout(500);

  // Boost pad view (the first boost strip sits around 8.5% of the course).
  await page.evaluate(() => { window.__game.setAutopilot(true); window.__game.advanceTo(0.06); });
  await page.waitForTimeout(450);
  await shot(page, '05-boost-pad-1920.png');

  // Move to a fast section, then take manual control and steer left.
  await page.evaluate(() => { window.__game.advanceTo(0.2); window.__game.setAutopilot(false); });
  await page.waitForTimeout(500);
  const beforeSteer = await page.evaluate(() => window.__game.state().player);
  await page.keyboard.down('KeyA');
  await page.waitForTimeout(250);
  const steerSample = await page.evaluate(() => window.__game.state().player);
  await page.waitForTimeout(650);
  await page.keyboard.up('KeyA');
  await page.waitForTimeout(150);
  const afterSteer = await page.evaluate(() => window.__game.state().player);
  const du = afterSteer.u - beforeSteer.u;
  check('steerInput', Math.abs(steerSample.inputSteer + 1) < 0.001, { inputSteer: steerSample.inputSteer });
  check('steerMovesMarble', Math.abs(du) > 0.05, { beforeU: beforeSteer.u, afterU: afterSteer.u, du });
  await shot(page, '04-steer-jump-1920.png');
  await page.evaluate(() => window.__game.setAutopilot(true));

  // Wind event: simulate in small chunks until a gust is live, then capture the HUD banner.
  let windCaptured = false;
  for (let i = 0; i < 48; i++) {
    const s = await page.evaluate(() => { window.__game.simulate(0.5); return window.__game.state(); });
    if (s.windTimer > 1.0) { windCaptured = true; break; }
    if (s.phase === 'finished') break;
  }
  if (windCaptured) {
    await page.waitForTimeout(120);
    await shot(page, '06-wind-1920.png');
  }
  check('windEvent', windCaptured, { windCaptured });

  // Arch / tunnel view and aerial camera.
  await page.evaluate(() => { window.__game.advanceTo(0.35); window.__game.setAutopilot(true); });
  await page.waitForTimeout(450);
  await shot(page, '07-arch-1920.png');
  await page.keyboard.press('KeyC');
  await page.waitForTimeout(500);
  await shot(page, '08-aerial-1920.png');
  await page.keyboard.press('KeyC');
  await page.evaluate(() => window.__game.advanceTo(0.7));
  await page.waitForTimeout(450);
  await shot(page, '09-late-race-1920.png');

  // 1080p frame timing during real play.
  await page.evaluate(() => window.__game.setAutopilot(true));
  report.fps['1920x1080'] = await measureFps(page, 4000);
  report.rendererInfo = await page.evaluate(() => window.__game.rendererInfo());
  report.raceAtPerf = await page.evaluate(() => window.__game.state());

  // 720p frame timing and UI layout screenshot.
  await page.setViewportSize({ width: 1280, height: 720 });
  await page.waitForTimeout(450);
  report.fps['1280x720'] = await measureFps(page, 3000);
  await shot(page, '10-race-1280x720.png');
  await page.setViewportSize({ width: 1920, height: 1080 });
  await page.waitForTimeout(450);

  // Finish and results.
  await page.evaluate(() => window.__game.advanceTo(1.1));
  await page.waitForTimeout(800);
  const finished = await page.evaluate(() => window.__game.state());
  const finishVisible = await page.locator('#screen-finish').isVisible();
  const splits = await page.locator('#splits-body tr').count();
  const finishRows = await page.locator('#finish-rows li').count();
  check('finish', finished.phase === 'finished' && !!finished.results, { phase: finished.phase, results: !!finished.results });
  check('resultsUI', finishVisible && splits === 3 && finishRows === 4, { finishVisible, splits, finishRows });
  check('raceDuration', finished.player.finishTime > 40 && finished.player.finishTime < 150, finished.player.finishTime);
  await shot(page, '11-results-1920.png');

  // Restart from the results button.
  await page.click('#btn-again');
  await page.waitForTimeout(500);
  const restarted = await page.evaluate(() => window.__game.state());
  const finishHidden = !(await page.locator('#screen-finish').isVisible());
  check('restart', restarted.phase === 'countdown' && restarted.time === 0 && finishHidden, {
    phase: restarted.phase, time: restarted.time, finishHidden,
  });
  await shot(page, '12-restart-1920.png');

  // Out-of-bounds reset: push the marble off the ribbon and simulate one step batch.
  await page.waitForTimeout(3800);
  await page.evaluate(() => { window.__game.setAutopilot(true); window.__game.advanceTo(0.62); window.__oobCount = 0; const orig = race.emit.bind(race); race.emit = (t, r, d) => { if (t === 'oob') window.__oobCount += 1; return orig(t, r, d); }; });
  const oob = await page.evaluate(() => {
    const p = race.player;
    const before = { s: p.s, progress: p.progress, cp: p.cpIndex + 1, respawn: p.respawnS };
    const f = track.sampleAtS(p.s);
    p.pos.addScaledVector(f.r, 20).addScaledVector(f.u, 5);
    window.__game.simulate(0.3);
    return { before, after: { s: p.s, progress: p.progress, cp: p.cpIndex + 1, respawn: p.respawnS }, oobCount: window.__oobCount };
  });
  check('oobReset', oob.after.s < oob.before.s - 20 && oob.oobCount >= 1, oob);

  // R -> checkpoint reset.
  await page.evaluate(() => { window.__game.setAutopilot(false); window.__game.simulate(0.4); });
  const resetBefore = await page.evaluate(() => window.__game.state().player);
  await page.evaluate(() => {
    window.dispatchEvent(new KeyboardEvent('keydown', { code: 'KeyR' }));
    window.dispatchEvent(new KeyboardEvent('keyup', { code: 'KeyR' }));
  });
  await page.waitForTimeout(150);
  const resetAfter = await page.evaluate(() => window.__game.state().player);
  check('rReset', Math.abs(resetAfter.s - resetAfter.checkpointS) < 8 && resetAfter.s <= resetBefore.s + 0.5, {
    before: resetBefore, after: resetAfter,
  });

  // Back to title.
  await page.evaluate(() => window.__game.menu());
  await page.waitForTimeout(300);
  check('backToTitle', await page.locator('#screen-start').isVisible(), {});

  check('consoleErrors', report.consoleErrors.length === 0, report.consoleErrors);
  check('pageErrors', report.pageErrors.length === 0, report.pageErrors);
  check('externalRequests', report.externalRequests.length === 0, report.externalRequests);
  check('requestFailures', report.requestFailures.length === 0, report.requestFailures);
  const shots1920 = report.screenshots.filter((s) => s.width === 1920 && s.height === 1080).length;
  check('screenshots1080', shots1920 >= 6, { count: shots1920 });
  check('fpsMeasured', report.fps['1920x1080'] && report.fps['1920x1080'].frames > 5, report.fps['1920x1080']);
  await context.close();

  // Environment rAF baseline (so low FPS on a loaded CI box is interpretable).
  const baseContext = await browser.newContext({ viewport: { width: 1920, height: 1080 } });
  const basePage = await baseContext.newPage();
  await basePage.setContent(`<canvas id="c" width="1920" height="1080"></canvas><script>
    const gl = document.getElementById('c').getContext('webgl2');
    function loop(){ gl.clearColor(0.2,0.1,0.3,1); gl.clear(gl.COLOR_BUFFER_BIT); requestAnimationFrame(loop); }
    loop();
  </script>`);
  report.fps.baselineBlank = await measureFps(basePage, 2500);
  await baseContext.close();

  // Video evidence: 12 s of real-time play, then trim/encode the last 10 s.
  const videoDir = path.join(os.tmpdir(), 'rolling-rush-video');
  fs.rmSync(videoDir, { recursive: true, force: true });
  fs.mkdirSync(videoDir, { recursive: true });
  const videoContext = await browser.newContext({
    viewport: { width: 1920, height: 1080 },
    deviceScaleFactor: 1,
    recordVideo: { dir: videoDir, size: { width: 1920, height: 1080 } },
  });
  const videoPage = await videoContext.newPage();
  const videoErrors = [];
  videoPage.on('pageerror', (e) => videoErrors.push(e.message));
  videoPage.on('console', (m) => { if (m.type() === 'error') videoErrors.push(m.text()); });
  await videoPage.goto(BASE_URL + '?seed=7319', { waitUntil: 'networkidle', timeout: 60000 });
  await videoPage.waitForFunction(() => window.__game && window.__game.state().phase === 'idle', null, { timeout: 20000 });
  await videoPage.click('#btn-start');
  await waitPhase(videoPage, 'racing', 25000);
  await videoPage.evaluate(() => { window.__game.setAutopilot(true); window.__game.advanceTo(0.12); });
  await videoPage.waitForTimeout(4200);
  await videoPage.keyboard.press('KeyC');
  await videoPage.waitForTimeout(2000);
  await videoPage.keyboard.press('KeyC');
  await videoPage.waitForTimeout(3800);
  const video = videoPage.video();
  await videoContext.close();
  check('videoPageErrors', videoErrors.length === 0, videoErrors);
  const webm = path.join(videoDir, 'rolling-rush-recording.webm');
  await video.saveAs(webm);
  report.video.source = webm;
  const mp4 = path.join(SHOTS, 'rolling-rush-race.mp4');
  const gif = path.join(SHOTS, 'rolling-rush-race.gif');
  try {
    execFileSync('ffmpeg', ['-y', '-sseof', '-10', '-i', webm, '-t', '10',
      '-c:v', 'libx264', '-preset', 'fast', '-crf', '23', '-pix_fmt', 'yuv420p',
      '-movflags', '+faststart', '-an', mp4], { stdio: 'pipe' });
    let gifArgs = ['-y', '-sseof', '-9', '-i', webm, '-t', '8',
      '-vf', 'fps=10,scale=960:-1:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=192:stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=3',
      '-loop', '0', gif];
    execFileSync('ffmpeg', gifArgs, { stdio: 'pipe' });
    if (fs.statSync(gif).size > 8 * 1024 * 1024) {
      gifArgs = ['-y', '-sseof', '-8', '-i', webm, '-t', '7',
        '-vf', 'fps=8,scale=800:-1:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=128:stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=3',
        '-loop', '0', gif];
      execFileSync('ffmpeg', gifArgs, { stdio: 'pipe' });
    }
    const mp4Info = JSON.parse(probe(mp4));
    const gifInfo = JSON.parse(probe(gif));
    report.video.mp4 = {
      file: path.relative(ROOT, mp4),
      bytes: fs.statSync(mp4).size,
      duration: parseFloat(mp4Info.format.duration),
      width: mp4Info.streams[0].width,
      height: mp4Info.streams[0].height,
    };
    report.video.gif = {
      file: path.relative(ROOT, gif),
      bytes: fs.statSync(gif).size,
      duration: parseFloat(gifInfo.format.duration),
      width: gifInfo.streams[0].width,
      height: gifInfo.streams[0].height,
    };
    check('mp4', report.video.mp4.width === 1920 && report.video.mp4.duration >= 8, report.video.mp4);
    check('gif', report.video.gif.bytes <= 8 * 1024 * 1024 && report.video.gif.duration >= 5, report.video.gif);
  } catch (e) {
    report.failures.push('videoEncode: ' + e.message);
  }
  try { fs.rmSync(videoDir, { recursive: true, force: true }); } catch (e) { /* ignore */ }

  await browser.close();
  report.finishedAt = new Date().toISOString();
  fs.writeFileSync(path.join(SHOTS, 'verify-report.json'), JSON.stringify(report, null, 2));
  console.log(JSON.stringify({
    gpu: report.gpu,
    three: report.threeRevision,
    loadavg: report.loadavg,
    fps: report.fps,
    renderer: report.rendererInfo,
    checks: Object.fromEntries(Object.entries(report.checks).map(([k, v]) => [k, v.ok])),
    failures: report.failures,
    video: report.video,
  }, null, 2));
  if (report.failures.length) process.exit(1);
}

main().catch((e) => {
  console.error('VERIFY CRASH', e.stack || e);
  fs.writeFileSync(path.join(SHOTS, 'verify-report.json'), JSON.stringify({
    ...report, crash: e.stack || String(e),
  }, null, 2));
  process.exit(2);
});
