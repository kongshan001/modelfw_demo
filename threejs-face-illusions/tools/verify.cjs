#!/usr/bin/env node
'use strict';

// 谁在看着你？· Playwright 验收 + 媒体采集
// 真实 GPU（headful）优先；查询 window.__demo 测试钩子；截图 / MP4 / GIF。
// 运行：DEMO_URL=http://127.0.0.1:8776/ node tools/verify.cjs

const fs = require('fs');
const path = require('path');
const os = require('os');
const { execFileSync } = require('child_process');

const playwrightPath = process.env.PLAYWRIGHT_MODULE
  || path.join(os.homedir(), 'node_modules', 'playwright');
const { chromium } = require(playwrightPath);

const ROOT = path.resolve(__dirname, '..');
const SHOTS = path.join(ROOT, 'shots');
const MEDIA = path.join(ROOT, 'media');
const TMP = fs.mkdtempSync(path.join(os.tmpdir(), 'face-illusions-'));
const DEMO_URL = process.env.DEMO_URL || 'http://127.0.0.1:8776/';
const HEADLESS = process.env.HEADLESS === '1';
fs.mkdirSync(SHOTS, { recursive: true });
fs.mkdirSync(MEDIA, { recursive: true });

const results = [];
let failures = 0;

function check(name, ok, detail = '') {
  const pass = Boolean(ok);
  results.push({ name, ok: pass, detail });
  if (!pass) failures += 1;
  console.log(`${pass ? 'PASS' : 'FAIL'} · ${name}${detail ? ` — ${detail}` : ''}`);
}

function info(msg) {
  console.log(msg);
}

function approx(a, b, tol = 0.6) {
  return Math.abs(Number(a) - Number(b)) <= tol;
}

function pngSize(file) {
  const buf = fs.readFileSync(file);
  if (buf.length < 24) return null;
  return { width: buf.readUInt32BE(16), height: buf.readUInt32BE(20) };
}

function ffprobe(file) {
  const out = execFileSync('ffprobe', ['-v', 'error', '-show_entries', 'format=duration,size', '-of', 'json', file], { encoding: 'utf8' });
  return JSON.parse(out).format;
}

async function measureFps(page, frames = 240) {
  return page.evaluate((n) => new Promise((resolve) => {
    const times = [];
    let last = performance.now();
    let count = 0;
    function tick(now) {
      times.push(now - last);
      last = now;
      count += 1;
      if (count < n) {
        requestAnimationFrame(tick);
      } else {
        const s = times.slice(10).sort((a, b) => a - b);
        const avg = s.reduce((a, b) => a + b, 0) / s.length;
        resolve({
          avgFps: +(1000 / avg).toFixed(1),
          p50: +s[Math.floor(s.length * 0.5)].toFixed(1),
          p95: +s[Math.floor(s.length * 0.95)].toFixed(1),
          frames: s.length,
          perf: window.__demo.getState().perf,
        });
      }
    }
    requestAnimationFrame(tick);
  }), frames);
}

async function launchBrowser() {
  if (!HEADLESS) {
    try {
      const browser = await chromium.launch({
        headless: false,
        args: ['--use-angle=gl', '--disable-background-timer-throttling', '--disable-renderer-backgrounding'],
      });
      return { browser, headful: true };
    } catch (err) {
      info(`headful launch failed: ${err.message}`);
    }
  }
  const browser = await chromium.launch({ headless: true, args: ['--use-angle=gl'] });
  return { browser, headful: false };
}

(async () => {
  const { browser, headful } = await launchBrowser();
  info(`Playwright: ${headful ? 'headful' : 'headless'} · ${DEMO_URL}`);

  const context = await browser.newContext({ viewport: { width: 1280, height: 720 }, deviceScaleFactor: 1 });
  const page = await context.newPage();
  const consoleMsgs = [];
  const pageErrors = [];
  const requests = [];
  const failedRequests = [];
  page.on('console', (msg) => consoleMsgs.push({ type: msg.type(), text: msg.text() }));
  page.on('pageerror', (err) => pageErrors.push(err.message));
  page.on('request', (req) => requests.push(req.url()));
  page.on('requestfailed', (req) => failedRequests.push({ url: req.url(), error: req.failure()?.errorText }));

  await page.goto(DEMO_URL, { waitUntil: 'load', timeout: 60000 });
  await page.waitForFunction(() => window.__demo && window.__demo.ready && window.__demo.frames > 12, null, { timeout: 30000 });

  const frames = (n = 3) => page.evaluate((count) => new Promise((resolve) => {
    let c = 0;
    function step() {
      c += 1;
      if (c >= count) resolve();
      else requestAnimationFrame(step);
    }
    requestAnimationFrame(step);
  }), n);
  const settle = async (n = 3) => { await frames(n); await page.waitForTimeout(140); };
  const state = () => page.evaluate(() => window.__demo.getState());
  const setP = (scene, key, value) => page.evaluate(([s, k, v]) => window.__demo.setParam(s, k, v), [scene, key, value]);
  const setScene = (name) => page.evaluate((n) => window.__demo.setScene(n), name);
  const shot = async (file) => {
    await settle(2);
    await page.screenshot({ path: path.join(SHOTS, file) });
  };
  const clickSel = async (selector) => {
    await page.locator(selector).click();
    await settle(2);
  };
  const panelTop = () => page.evaluate(() => { document.querySelector('.panel-scroll').scrollTop = 0; });

  // ---------- 环境 ----------
  const gpu = await page.evaluate(() => {
    const gl = window.__demo.renderer.getContext();
    const ext = gl.getExtension('WEBGL_debug_renderer_info');
    return {
      vendor: ext ? gl.getParameter(ext.UNMASKED_VENDOR_WEBGL) : 'n/a',
      renderer: ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : 'n/a',
      webgl2: window.__demo.getState().webgl2,
      dpr: window.devicePixelRatio,
      canvas: [window.__demo.renderer.domElement.width, window.__demo.renderer.domElement.height],
    };
  });
  check('WebGL2 context + demo ready', gpu.webgl2, `${gpu.vendor} / ${gpu.renderer} / buffer ${gpu.canvas.join('×')}`);
  check('real GPU (not SwiftShader)', !/swiftshader|software/i.test(gpu.renderer), gpu.renderer);

  // ---------- 性能（在截图/多上下文之前，fresh page；3 次采样取中位） ----------
  info('\n## 性能（真实 GPU，vsync，3 次采样取中位）');
  await page.bringToFront();
  await page.waitForTimeout(2500);
  await page.evaluate(() => window.__demo.reset());
  await frames(90);
  const samplesA = [];
  for (let i = 0; i < 3; i++) {
    samplesA.push(await measureFps(page, 300));
    await page.waitForTimeout(400);
  }
  const medianSample = (arr) => [...arr].sort((a, b) => a.p95 - b.p95)[Math.floor(arr.length / 2)];
  const perfA = medianSample(samplesA);
  await setScene('portrait');
  await page.waitForTimeout(800);
  const samplesB = [];
  for (let i = 0; i < 3; i++) {
    samplesB.push(await measureFps(page, 240));
    await page.waitForTimeout(400);
  }
  const perfB = medianSample(samplesB);
  await setScene('mask');
  await page.evaluate(() => window.__demo.reset());
  await settle(3);
  const sampleText = (arr) => arr.map((s) => `${s.avgFps}/${s.p95}ms`).join(', ');
  check('A 1280×720 ≥50 FPS（目标 60，中位）', perfA.avgFps >= 50, `samples avg/p95 = ${sampleText(samplesA)} · loadavg=${os.loadavg().map((n) => n.toFixed(1)).join('/')}`);
  check('A P95 ≤33.3ms（30fps 硬线，中位）', perfA.p95 <= 33.3, `samples p95 = ${samplesA.map((s) => s.p95 + 'ms').join(' / ')}`);
  check('B 1280×720 ≥50 FPS（中位）', perfB.avgFps >= 50, `samples avg/p95 = ${sampleText(samplesB)}`);

  // ---------- 场景 A ----------
  info('\n## 场景 A · 空心脸错觉');
  await setScene('mask');
  await page.evaluate(() => window.__demo.reset());
  await settle(4);
  let st = await state();
  check('A 默认：凹面 / 正常光照 / 错觉成立',
    st.scene === 'mask' && st.mask.geometry === 'concave' && st.mask.reveal === 'normal' && st.mask.readout.level === 'ok',
    `${st.mask.readout.status} · view=${st.mask.readout.view}°`);
  check('A 几何预算（约 20k tris / 低 draw calls）', st.perf.triangles > 10000 && st.perf.drawCalls > 0 && st.perf.drawCalls < 40,
    `tris=${st.perf.triangles} dc=${st.perf.drawCalls}`);
  await shot('01_mask_illusion.png');

  const depthUi = await page.evaluate(() => {
    const input = document.querySelector('input[data-key="depth"]');
    input.value = '1.2';
    input.dispatchEvent(new Event('input', { bubbles: true }));
    return input.closest('.ctl').querySelector('output').textContent;
  });
  st = await state();
  check('A 滑块操作（凹深）', approx(st.mask.depth, 1.2, 0.001) && depthUi.includes('1.20'),
    `depth=${st.mask.depth} output=${depthUi}`);
  await setP('mask', 'depth', 1);

  const stageBox = await page.locator('#stage').boundingBox();
  const az0 = (await state()).mask.az;
  await page.mouse.move(stageBox.x + stageBox.width / 2, stageBox.y + stageBox.height / 2);
  await page.mouse.down();
  await page.mouse.move(stageBox.x + stageBox.width / 2 + 140, stageBox.y + stageBox.height / 2 + 26, { steps: 8 });
  await page.mouse.up();
  await settle(3);
  st = await state();
  check('A 画布拖拽旋转', Math.abs(st.mask.az - az0) > 8, `az ${az0}° → ${st.mask.az}°`);

  const r0 = st.mask.radius;
  await page.mouse.move(stageBox.x + stageBox.width / 2, stageBox.y + stageBox.height / 2);
  await page.mouse.wheel(0, -240);
  await settle(2);
  st = await state();
  check('A 滚轮缩放', Math.abs(st.mask.radius - r0) > 0.1, `radius ${r0.toFixed(2)} → ${st.mask.radius.toFixed(2)}`);

  await setP('mask', 'az', 40);
  await setP('mask', 'el', 18);
  await setP('mask', 'radius', 5.6);
  await setP('mask', 'reveal', 'normal');
  await setP('mask', 'geometry', 'concave');
  await settle(4);
  st = await state();
  check('A 40° 侧视：错觉仍成立', st.mask.readout.level === 'ok' && Math.abs(st.mask.readout.view - 40) <= 2,
    st.mask.readout.status);
  await shot('02_mask_side.png');

  await clickSel('button[data-key="geometry"][data-value="convex"]');
  st = await state();
  check('A 凸面对照切换', st.mask.geometry === 'convex' && st.mask.readout.geom === '凸面' && st.mask.readout.level === 'warn',
    st.mask.readout.status);
  await shot('09_mask_convex.png');
  await clickSel('button[data-key="geometry"][data-value="concave"]');

  await clickSel('button[data-key="reveal"][data-value="wire"]');
  st = await state();
  const wireVisible = await page.evaluate(() => window.__demo.mask.debug.coarseWire.visible);
  check('A 线框揭示（稀疏网格）', st.mask.reveal === 'wire' && st.mask.readout.level === 'off' && wireVisible,
    st.mask.readout.status);
  await shot('03_mask_wire.png');

  await clickSel('button[data-key="reveal"][data-value="clip"]');
  st = await state();
  check('A 剖切揭示', st.mask.reveal === 'clip' && st.mask.readout.level === 'off', st.mask.readout.status);
  await shot('04_mask_clip.png');

  await clickSel('button[data-key="reveal"][data-value="normals"]');
  st = await state();
  check('A 法线揭示', st.mask.reveal === 'normals' && st.mask.readout.level === 'off', st.mask.readout.status);
  await clickSel('button[data-key="reveal"][data-value="normal"]');

  await clickSel('button[data-preset="mask-light"]');
  st = await state();
  check('A 光照反转使错觉失效', st.mask.lightEl < 0 && st.mask.readout.level === 'off', st.mask.readout.status);
  await shot('05_mask_light_reversed.png');

  await clickSel('button[data-preset="mask-illusion"]');
  const view1 = (await state()).mask.readout.view;
  await page.waitForTimeout(900);
  const view2 = (await state()).mask.readout.view;
  st = await state();
  check('A 预设 + 自动环视动画', st.mask.autoRotate === true && view1 !== view2, `view ${view1}° → ${view2}°`);
  await setP('mask', 'autoRotate', false);

  await page.locator('#reset-all').click();
  await settle(4);
  st = await state();
  check('A 一键重置', st.scene === 'mask' && approx(st.mask.az, 16, 0.01) && st.mask.geometry === 'concave'
    && st.mask.reveal === 'normal' && st.portrait.pan === 0 && st.portrait.yaw === 3,
    `az=${st.mask.az} reveal=${st.mask.reveal} portrait=${st.portrait.yaw}°/${st.portrait.pan}°`);

  // ---------- 场景 B ----------
  info('\n## 场景 B · 蒙娜丽莎效应');
  await clickSel('button[data-scene-tab="portrait"]');
  await panelTop();
  st = await state();
  check('B 场景切换 + 默认错觉成立', st.scene === 'portrait' && st.portrait.readout.error <= 5 && st.portrait.readout.level === 'ok',
    st.portrait.readout.status);

  await setP('portrait', 'yaw', 0);
  await setP('portrait', 'pan', 3);
  await setP('portrait', 'eyeMode', 'fixed');
  await setP('portrait', 'eyeAim', 0);
  await settle(4);
  st = await state();
  check('B 固定眼球 3° 偏差：仍像在看你', Math.abs(st.portrait.readout.error - 3) < 0.2 && st.portrait.readout.level === 'ok',
    st.portrait.readout.status);
  await shot('06_portrait_fixed_ok.png');

  await page.evaluate(() => {
    const input = document.querySelector('input[data-key="yaw"]');
    input.value = '10';
    input.dispatchEvent(new Event('input', { bubbles: true }));
  });
  await settle(3);
  st = await state();
  check('B 头部偏转滑块', Math.round(st.portrait.yaw) === 10 && st.portrait.readout.error > 5,
    `yaw=${st.portrait.yaw}° error=${st.portrait.readout.error.toFixed(1)}°`);
  await setP('portrait', 'yaw', 0);

  await clickSel('button[data-preset="portrait-break"]');
  st = await state();
  const gaugeOver = await page.evaluate(() => document.querySelector('.gauge-track').classList.contains('is-over'));
  check('B >5° 失效 + 误差计告警', st.portrait.readout.error > 5 && st.portrait.readout.level === 'off' && gaugeOver,
    st.portrait.readout.status);
  await shot('07_portrait_fixed_fail.png');

  await clickSel('button[data-preset="portrait-track"]');
  st = await state();
  const pupil = await page.evaluate(() => {
    const mesh = window.__demo.portrait.debug.pupilMeshes[0];
    return { x: mesh.position.x, eyeX: (410 / 1024 - 0.5) * 1.6 };
  });
  check('B 真实追踪：误差 ≈0°（24° 视角）', st.portrait.eyeMode === 'tracking' && st.portrait.readout.error < 0.6 && st.portrait.readout.level === 'ok',
    st.portrait.readout.status);
  check('B 追踪瞳孔发生位移', Math.abs(pupil.x - pupil.eyeX) > 0.004, `pupil Δx=${(pupil.x - pupil.eyeX).toFixed(4)}`);
  const aimDisabled = await page.evaluate(() => document.querySelector('input[data-key="eyeAim"]').disabled);
  check('B 追踪模式下眼球朝向滑块禁用', aimDisabled, '');
  await shot('08_portrait_tracking.png');

  await clickSel('button[data-key="eyeMode"][data-value="fixed"]');
  await setP('portrait', 'yaw', 0);
  await setP('portrait', 'pan', 3);
  await setP('portrait', 'eyeAim', 12);
  await settle(4);
  const pupil2 = await page.evaluate(() => window.__demo.portrait.debug.pupilMeshes[0].position.x);
  check('B 固定模式眼球朝向滑杆可见位移', Math.abs(pupil2 - (-0.1594)) > 0.03, `pupil x=${pupil2.toFixed(4)}`);
  await setP('portrait', 'eyeAim', 0);

  // ---------- 快捷键 ----------
  await page.keyboard.press('a');
  await settle(2);
  st = await state();
  check('快捷键 A → 场景 A', st.scene === 'mask', '');
  await page.keyboard.press('b');
  await settle(2);
  st = await state();
  check('快捷键 B → 场景 B', st.scene === 'portrait', '');
  await page.keyboard.press('r');
  await settle(3);
  st = await state();
  check('快捷键 R → 重置', st.scene === 'mask' && approx(st.mask.az, 16, 0.01), '');

  // ---------- 移动端 ----------
  info('\n## 移动端');
  const mobileCtx = await browser.newContext({
    viewport: { width: 390, height: 844 },
    deviceScaleFactor: 1,
    isMobile: true,
    hasTouch: true,
  });
  const mobile = await mobileCtx.newPage();
  const mobileErrors = [];
  mobile.on('pageerror', (e) => mobileErrors.push(e.message));
  await mobile.goto(DEMO_URL, { waitUntil: 'load', timeout: 60000 });
  await mobile.waitForFunction(() => window.__demo && window.__demo.frames > 8, null, { timeout: 30000 });
  const layout = await mobile.evaluate(() => ({
    innerWidth: window.innerWidth,
    scrollWidth: document.documentElement.scrollWidth,
    stage: document.querySelector('.stage-shell').getBoundingClientRect().toJSON(),
    tabs: !!document.querySelector('.scene-tabs'),
  }));
  check('移动端 390×844 无横向溢出', layout.scrollWidth <= layout.innerWidth + 1,
    `scrollWidth=${layout.scrollWidth} innerWidth=${layout.innerWidth}`);
  check('移动端舞台与场景切换可见', layout.stage.width > 300 && layout.stage.height > 250 && layout.tabs,
    `stage=${Math.round(layout.stage.width)}×${Math.round(layout.stage.height)}`);
  await mobile.screenshot({ path: path.join(SHOTS, '10_mobile_mask.png') });
  await mobile.locator('button[data-key="reveal"][data-value="wire"]').tap();
  await mobile.waitForTimeout(250);
  const mobileWire = await mobile.evaluate(() => window.__demo.getState().mask.reveal);
  check('移动端触摸操作（线框）', mobileWire === 'wire', `reveal=${mobileWire}`);
  await mobile.locator('button[data-scene-tab="portrait"]').tap();
  await mobile.waitForTimeout(500);
  await mobile.screenshot({ path: path.join(SHOTS, '11_mobile_portrait.png') });
  const mobileScene = await mobile.evaluate(() => window.__demo.getState().scene);
  check('移动端切换场景 B', mobileScene === 'portrait', '');
  check('移动端 0 pageerror', mobileErrors.length === 0, mobileErrors.join(' | '));
  await mobileCtx.close();

  // ---------- 控制台 / 网络 ----------
  info('\n## 控制台 / 网络');
  const errors = consoleMsgs.filter((m) => m.type === 'error');
  const warnings = consoleMsgs.filter((m) => m.type === 'warning');
  check('console error = 0', errors.length === 0, errors.map((m) => m.text).join(' | '));
  check('console warning = 0', warnings.length === 0, warnings.map((m) => m.text).join(' | '));
  check('pageerror = 0', pageErrors.length === 0, pageErrors.join(' | '));
  const origin = new URL(DEMO_URL).origin;
  const external = requests.filter((u) => {
    if (u.startsWith('data:') || u.startsWith('blob:')) return false;
    try { return new URL(u).origin !== origin; } catch { return true; }
  });
  check('无外部请求 / 无 CDN', external.length === 0, external.join(' | '));
  check('无失败请求', failedRequests.length === 0, failedRequests.map((r) => r.url).join(' | '));

  // ---------- 截图尺寸 ----------
  const desktopShots = [
    '01_mask_illusion.png', '02_mask_side.png', '03_mask_wire.png', '04_mask_clip.png',
    '05_mask_light_reversed.png', '06_portrait_fixed_ok.png', '07_portrait_fixed_fail.png',
    '08_portrait_tracking.png', '09_mask_convex.png',
  ];
  const badSizes = [];
  for (const name of desktopShots) {
    const file = path.join(SHOTS, name);
    const size = fs.existsSync(file) ? pngSize(file) : null;
    if (!size || size.width !== 1280 || size.height !== 720) badSizes.push(`${name}:${size ? `${size.width}×${size.height}` : 'missing'}`);
  }
  check(`桌面截图 ≥6 张 1280×720（实际 ${desktopShots.length} 张）`, badSizes.length === 0, badSizes.join(' | '));

  // ---------- 视频 / GIF ----------
  info('\n## 视频 / GIF');
  let videoInfo = null;
  try {
    const videoCtx = await browser.newContext({
      viewport: { width: 1280, height: 720 },
      deviceScaleFactor: 1,
      recordVideo: { dir: TMP, size: { width: 1280, height: 720 } },
    });
    const vp = await videoCtx.newPage();
    await vp.goto(DEMO_URL, { waitUntil: 'load', timeout: 60000 });
    await vp.waitForFunction(() => window.__demo && window.__demo.frames > 10, null, { timeout: 30000 });
    const vSet = (scene, key, value) => vp.evaluate(([s, k, v]) => window.__demo.setParam(s, k, v), [scene, key, value]);
    const vScene = (name) => vp.evaluate((n) => window.__demo.setScene(n), name);
    const wait = (ms) => vp.waitForTimeout(ms);

    await vp.evaluate(() => window.__demo.reset());
    await vScene('mask');
    await vSet('mask', 'az', 12);
    await vSet('mask', 'autoRotate', true);
    await wait(1500);
    await vSet('mask', 'autoRotate', false);
    await vSet('mask', 'az', 28);
    await vSet('mask', 'reveal', 'wire');
    await wait(1300);
    await vSet('mask', 'reveal', 'clip');
    await vSet('mask', 'az', 40);
    await wait(1300);
    await vSet('mask', 'reveal', 'normal');
    await vSet('mask', 'lightEl', -28);
    await vSet('mask', 'lightAz', 12);
    await vSet('mask', 'lightInt', 2.6);
    await wait(1300);
    await vSet('mask', 'lightEl', 52);
    await vScene('portrait');
    await vSet('portrait', 'yaw', 0);
    await vSet('portrait', 'pan', 3);
    await vSet('portrait', 'eyeMode', 'fixed');
    await wait(1100);
    await vSet('portrait', 'pan', 13);
    await wait(1400);
    await vSet('portrait', 'eyeMode', 'tracking');
    await vSet('portrait', 'yaw', 12);
    await vSet('portrait', 'pan', 24);
    await wait(1700);

    const videoHandle = vp.video();
    await vp.close();
    const rawVideo = await videoHandle.path();
    await videoCtx.close();
    const mp4 = path.join(MEDIA, 'face-illusions-10s.mp4');
    const gif = path.join(MEDIA, 'face-illusions-10s.gif');
    // 录屏包含页面加载段；从 1.4s 起裁 10.6s，覆盖 成立/揭示/失效/追踪
    execFileSync('ffmpeg', ['-y', '-hide_banner', '-loglevel', 'error', '-i', rawVideo,
      '-ss', '1.3', '-t', '10.3',
      '-vf', 'scale=1280:720:flags=lanczos,fps=30', '-c:v', 'libx264', '-preset', 'medium', '-crf', '20',
      '-pix_fmt', 'yuv420p', '-movflags', '+faststart', mp4]);
    execFileSync('ffmpeg', ['-y', '-hide_banner', '-loglevel', 'error', '-i', mp4,
      '-vf', 'fps=12,scale=880:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=160[p];[b][p]paletteuse=dither=bayer', gif]);
    const vf = ffprobe(mp4);
    const gf = ffprobe(gif);
    const gifBytes = fs.statSync(gif).size;
    check('10s MP4 生成', Number(vf.duration) >= 9 && Number(vf.duration) <= 12, `${vf.duration}s / ${(Number(vf.size) / 1048576).toFixed(1)}MB`);
    check('GIF 生成且 ≤8MB', gifBytes <= 8 * 1048576 && Number(gf.duration) >= 9, `${gf.duration}s / ${(gifBytes / 1048576).toFixed(2)}MB`);
    videoInfo = { mp4: path.relative(ROOT, mp4), gif: path.relative(ROOT, gif), mp4Duration: vf.duration, gifDuration: gf.duration, gifBytes };
  } catch (err) {
    check('视频/GIF 采集', false, err.message);
  }

  // ---------- 报告 ----------
  const report = {
    url: DEMO_URL,
    headful,
    gpu,
    results,
    failures,
    console: consoleMsgs,
    pageErrors,
    externalRequests: external,
    failedRequests,
    perf: { mask: perfA, portrait: perfB, maskSamples: samplesA, portraitSamples: samplesB, loadavg: os.loadavg() },
    screenshots: desktopShots.map((name) => `shots/${name}`),
    mobileScreenshots: ['shots/10_mobile_mask.png', 'shots/11_mobile_portrait.png'],
    video: videoInfo,
    generatedAt: new Date().toISOString(),
  };
  fs.writeFileSync(path.join(SHOTS, 'verify-report.json'), JSON.stringify(report, null, 2));

  info(`\n================ ${failures === 0 ? 'ALL PASS' : `${failures} FAILURE(S)`} ================`);
  info(`GPU: ${gpu.renderer}`);
  info(`FPS: A ${perfA.avgFps} (p95 ${perfA.p95}ms) · B ${perfB.avgFps} (p95 ${perfB.p95}ms)`);
  if (videoInfo) info(`Video: ${videoInfo.mp4} · GIF: ${videoInfo.gif}`);

  await context.close();
  await browser.close();
  process.exit(failures === 0 ? 0 : 1);
})().catch((err) => {
  console.error('VERIFY CRASHED:', err);
  process.exit(2);
});
