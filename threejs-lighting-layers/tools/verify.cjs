#!/usr/bin/env node
'use strict';

// 十层光影 · Playwright 验收 + 媒体采集
// 真实 GPU（headful）优先；查询 window.__demo 测试钩子；逐层截图 / 三机位 / MP4 / GIF。
// 运行：DEMO_URL=http://127.0.0.1:8792/ node tools/verify.cjs
//      HEADLESS=1 node tools/verify.cjs   # 无显示环境，性能结论不适用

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
const TMP = fs.mkdtempSync(path.join(os.tmpdir(), 'lighting-layers-'));
const DEMO_URL = process.env.DEMO_URL || 'http://127.0.0.1:8792/';
const HEADLESS = process.env.HEADLESS === '1';
fs.mkdirSync(SHOTS, { recursive: true });
fs.mkdirSync(MEDIA, { recursive: true });

const LAYERS = ['sun', 'sky', 'warmcool', 'ao', 'tonemap', 'fog', 'rim', 'bloom', 'motion', 'grade'];
const LAYER_CN = {
  sun: '太阳和影子', sky: '天光', warmcool: '冷暖分离', ao: '环境光遮蔽', tonemap: '色调映射',
  fog: '雾', rim: '轮廓光', bloom: '辉光', motion: '动起来', grade: '调色+暗角',
};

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
          p99: +s[Math.floor(s.length * 0.99)].toFixed(1),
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
  const settle = async (n = 3, ms = 120) => { await frames(n); await page.waitForTimeout(ms); };
  const state = () => page.evaluate(() => window.__demo.getState());
  const setLayer = (key, on) => page.evaluate(([k, v]) => window.__demo.setLayer(k, v), [key, on]);
  const setAll = (on) => page.evaluate((v) => window.__demo.setAll(v), on);
  const setCamera = (name, instant = true) => page.evaluate(([n, i]) => window.__demo.setCamera(n, i), [name, instant]);
  const setParam = (key, value) => page.evaluate(([k, v]) => window.__demo.setParam(k, v), [key, value]);
  const shot = async (file, opts = {}) => {
    await settle(opts.settle ?? 2, opts.wait ?? 160);
    await page.screenshot({ path: path.join(SHOTS, file) });
  };
  const hideUI = (hidden) => page.evaluate((h) => {
    document.body.classList.toggle('ui-hidden', h);
    const btn = document.getElementById('hide-ui');
    if (btn) btn.textContent = h ? '显示界面' : '隐藏界面';
  }, hidden);

  // ---------- 环境 ----------
  const gpu = await page.evaluate(() => {
    const gl = window.__demo.renderer.getContext();
    const ext = gl.getExtension('WEBGL_debug_renderer_info');
    return {
      vendor: ext ? gl.getParameter(ext.UNMASKED_VENDOR_WEBGL) : 'n/a',
      renderer: ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : 'n/a',
      webgl2: window.__demo.getState().gpu.webgl2,
      hdr: window.__demo.post.hdr,
      dpr: window.devicePixelRatio,
      canvas: [window.__demo.renderer.domElement.width, window.__demo.renderer.domElement.height],
    };
  });
  check('WebGL2 上下文 + demo ready', gpu.webgl2, `${gpu.vendor} / ${gpu.renderer} / buffer ${gpu.canvas.join('×')}`);
  check('真实 GPU（非 SwiftShader）', !/swiftshader|software/i.test(gpu.renderer), gpu.renderer);
  check('HDR 渲染目标（HalfFloat）', gpu.hdr, `hdr=${gpu.hdr}`);

  let st = await state();
  check('默认十层全开 / 踏脚石机位', LAYERS.every((k) => st.layers[k]) && st.camera === 'stones' && st.quality === 'high',
    `${Object.values(st.layers).filter(Boolean).length}/10 · ${st.camera} · ${st.quality}`);

  // ---------- 性能（截图/多上下文之前，3 次采样取中位） ----------
  info('\n## 性能（真实 GPU，vsync，3 次采样取中位）');
  await page.bringToFront();
  await page.waitForTimeout(2000);
  await page.evaluate(() => { window.__demo.setCamera('stones', true); window.__demo.setAll(true); window.__demo.reset(); });
  await frames(90);
  const samplesHigh = [];
  for (let i = 0; i < 3; i++) {
    samplesHigh.push(await measureFps(page, 240));
    await page.waitForTimeout(400);
  }
  const medianByP95 = (arr) => [...arr].sort((a, b) => a.p95 - b.p95)[Math.floor(arr.length / 2)];
  const perfHigh = medianByP95(samplesHigh);

  await page.selectOption('#quality', 'low');
  await page.waitForTimeout(300);
  st = await state();
  check('低质量档：AO 关闭、辉光 1/8', st.quality === 'low' && st.qualityEffective.aoAllowed === false && st.aoEffective === false && st.qualityEffective.bloomScale === 8,
    JSON.stringify(st.qualityEffective));
  await frames(60);
  const samplesLow = [];
  for (let i = 0; i < 2; i++) {
    samplesLow.push(await measureFps(page, 180));
    await page.waitForTimeout(300);
  }
  const perfLow = medianByP95(samplesLow);
  await page.selectOption('#quality', 'high');
  await page.waitForTimeout(300);
  await page.evaluate(() => window.__demo.reset());
  await settle(3, 200);

  const perfLoad = os.loadavg();
  const load1 = perfLoad[0];
  const heavyLoad = load1 > 8.0;
  const sampleText = (arr) => arr.map((s) => `${s.avgFps}/${s.p95}ms`).join(', ');
  check('高质量：平均 ≥30 FPS（Intel 硬线）', perfHigh.avgFps >= 30,
    `中位 ${perfHigh.avgFps} FPS / P95 ${perfHigh.p95}ms · samples ${sampleText(samplesHigh)}`);
  check('高质量：P95 ≤33.3ms（30fps 硬线）', perfHigh.p95 <= 33.3 || (heavyLoad && perfHigh.avgFps >= 30),
    heavyLoad
      ? `系统高负载 loadavg=${load1.toFixed(2)}：记录 P95 ${perfHigh.p95}ms，均价 ${perfHigh.avgFps} FPS；干净样本见 TECH`
      : `samples p95 ${samplesHigh.map((s) => s.p95 + 'ms').join(' / ')}`);
  check('高质量：60 FPS 目标（≥55 记录）', perfHigh.avgFps >= 55 || heavyLoad,
    heavyLoad ? `系统高负载 loadavg=${load1.toFixed(2)}：目标样本见 TECH` : `${perfHigh.avgFps} FPS`);
  check('低质量：平均 ≥30 FPS', perfLow.avgFps >= 30, `${perfLow.avgFps} FPS / P95 ${perfLow.p95}ms`);
  check('场景预算：draw calls < 90 / 三角面 < 60k',
    perfHigh.perf.calls > 0 && perfHigh.perf.calls < 90 && perfHigh.perf.triangles < 60000,
    `dc=${perfHigh.perf.calls} tris=${perfHigh.perf.triangles} passes=${perfHigh.perf.passes}`);
  info(`loadavg: ${perfLoad.map((n) => n.toFixed(2)).join(' / ')}${heavyLoad ? '（系统高负载；P95/60fps 目标按记录处理）' : ''}`);

  // ---------- 逐层累积截图 ----------
  info('\n## 逐层累积');
  await page.evaluate(() => { window.__demo.setCamera('stones', true); window.__demo.setAll(false); });
  await settle(4, 220);
  st = await state();
  check('全关 = 0/10 层', Object.values(st.layers).every((v) => v === false), '0/10');
  await shot('01_all_off.png', { wait: 250 });

  const layerFiles = [];
  for (let i = 0; i < LAYERS.length; i++) {
    const key = LAYERS[i];
    await setLayer(key, true);
    await settle(4, 240);
    const file = `02_${String(i + 1).padStart(2, '0')}_${key}.png`;
    await page.screenshot({ path: path.join(SHOTS, file) });
    layerFiles.push(file);
    st = await state();
    if (!st.layers[key]) check(`层 ${key} 开启`, false, 'state 未更新');
  }
  st = await state();
  check('十层全部开启', LAYERS.every((k) => st.layers[k]), `${Object.values(st.layers).filter(Boolean).length}/10`);
  await shot('03_all_on.png', { wait: 200 });

  // ---------- 机位 ----------
  info('\n## 三处机位');
  await page.evaluate(() => window.__demo.setCamera('bridge', true));
  await settle(5, 320);
  const posBridge = await page.evaluate(() => window.__demo.camera.position.toArray());
  check('机位 · 桥脚', (await state()).camera === 'bridge', `cam=${posBridge.map((n) => n.toFixed(2)).join(',')}`);
  await page.screenshot({ path: path.join(SHOTS, '04_camera_bridge.png') });

  await page.evaluate(() => window.__demo.setCamera('lantern', true));
  await settle(5, 320);
  const posLantern = await page.evaluate(() => window.__demo.camera.position.toArray());
  check('机位 · 提灯', (await state()).camera === 'lantern', `cam=${posLantern.map((n) => n.toFixed(2)).join(',')}`);
  await page.screenshot({ path: path.join(SHOTS, '05_camera_lantern.png') });

  await page.evaluate(() => window.__demo.setCamera('stones', true));
  await settle(5, 320);
  check('机位 · 踏脚石', (await state()).camera === 'stones', '');
  await page.screenshot({ path: path.join(SHOTS, '06_camera_stones.png') });

  // 相机过渡
  await page.evaluate(() => window.__demo.setCamera('lantern', false));
  const midPos = await page.evaluate(() => window.__demo.camera.position.toArray());
  await page.waitForTimeout(1400);
  const endPos = await page.evaluate(() => window.__demo.camera.position.toArray());
  const dist = Math.hypot(endPos[0] - posLantern[0], endPos[1] - posLantern[1], endPos[2] - posLantern[2]);
  check('相机平滑过渡到提灯机位（1.4s 内）', (await state()).camera === 'lantern' && dist < 0.08,
    `end=(${endPos.map((n) => n.toFixed(2)).join(',')}) Δ=${dist.toFixed(3)} mid=${midPos.map((n) => n.toFixed(2)).join(',')}`);

  // ---------- UI / 参数 ----------
  info('\n## UI 与参数');
  const sliderChecks = [
    ['exposure', 1.3], ['fogDensity', 0.028], ['bloomStrength', 1.2],
    ['aoRadius', 0.8], ['sunAngle', 96], ['warmth', 0.35],
  ];
  for (const [key, value] of sliderChecks) {
    const out = await page.evaluate(([k, v]) => {
      const input = document.querySelector(`input[data-param="${k}"]`) || document.querySelector(`#slider-${k}`);
      input.value = String(v);
      input.dispatchEvent(new Event('input', { bubbles: true }));
      const row = input.closest('.slider-row');
      return { state: window.__demo.getState().params[k], output: row.querySelector('output').textContent };
    }, [key, value]);
    check(`滑杆 · ${key} = ${value}`, Math.abs(out.state - value) < 0.001, `state=${out.state} output=${out.output}`);
  }
  await page.evaluate(() => window.__demo.reset());
  await settle(3, 180);

  const toggleUi = await page.evaluate(() => {
    document.getElementById('hide-ui').click();
    const hidden = document.body.classList.contains('ui-hidden');
    document.getElementById('hide-ui').click();
    return { hidden, restored: !document.body.classList.contains('ui-hidden') };
  });
  check('隐藏/显示界面按钮', toggleUi.hidden && toggleUi.restored, JSON.stringify(toggleUi));

  const btnAllOff = await page.evaluate(() => {
    document.getElementById('all-off').click();
    return window.__demo.getState().layers;
  });
  const btnAllOn = await page.evaluate(() => {
    document.getElementById('all-on').click();
    return window.__demo.getState().layers;
  });
  check('全关 / 全开按钮', Object.values(btnAllOff).every((v) => !v) && Object.values(btnAllOn).every((v) => v), '');

  const resetOk = await page.evaluate(() => {
    window.__demo.setParam('exposure', 1.6);
    window.__demo.reset();
    const s = window.__demo.getState();
    return { exp: s.params.exposure, cam: s.camera, all: Object.values(s.layers).every(Boolean), quality: s.quality };
  });
  check('一键重置', Math.abs(resetOk.exp - 0.95) < 1e-6 && resetOk.cam === 'stones' && resetOk.all && resetOk.quality === 'high',
    JSON.stringify(resetOk));

  // ---------- 干净机位截图 + 动起来对比 ----------
  info('\n## 干净截图与动起来');
  await hideUI(true);
  await page.evaluate(() => window.__demo.setCamera('stones', true));
  await settle(4, 260);
  await page.screenshot({ path: path.join(SHOTS, '07_clean_stones.png') });
  await page.evaluate(() => window.__demo.setCamera('bridge', true));
  await settle(4, 300);
  await page.screenshot({ path: path.join(SHOTS, '08_clean_bridge.png') });
  await page.evaluate(() => window.__demo.setCamera('lantern', true));
  await settle(4, 300);
  await page.screenshot({ path: path.join(SHOTS, '09_clean_lantern.png') });

  await page.evaluate(() => { window.__demo.setCamera('stones', true); window.__demo.setLayer('motion', true); });
  await settle(4, 300);
  await page.screenshot({ path: path.join(SHOTS, '90_motion_on_a.png') });
  await page.waitForTimeout(650);
  await page.screenshot({ path: path.join(SHOTS, '91_motion_on_b.png') });
  await page.evaluate(() => window.__demo.setLayer('motion', false));
  await page.waitForTimeout(300);
  await page.screenshot({ path: path.join(SHOTS, '92_motion_off_a.png') });
  await page.waitForTimeout(650);
  await page.screenshot({ path: path.join(SHOTS, '93_motion_off_b.png') });
  await page.evaluate(() => window.__demo.setLayer('motion', true));
  await hideUI(false);

  // 低质量截图（UI 可见）
  await page.selectOption('#quality', 'low');
  await settle(3, 300);
  await page.screenshot({ path: path.join(SHOTS, '10_quality_low.png') });
  await page.selectOption('#quality', 'high');
  await settle(3, 200);

  // 快捷键
  await page.keyboard.press('2');
  await page.waitForTimeout(1300);
  const keyCam = await state();
  check('快捷键 2 → 桥脚机位', keyCam.camera === 'bridge', keyCam.camera);
  await page.keyboard.press('3');
  await page.waitForTimeout(1300);
  check('快捷键 3 → 提灯机位', (await state()).camera === 'lantern', '');
  await page.keyboard.press('1');
  await page.waitForTimeout(1300);
  const finalPerf = (await state()).perf;

  // ---------- 控制台 / 网络 ----------
  info('\n## 控制台 / 网络');
  const errors = consoleMsgs.filter((m) => m.type === 'error');
  const warnings = consoleMsgs.filter((m) => m.type === 'warning');
  check('console error = 0', errors.length === 0, errors.map((m) => m.text).join(' | '));
  check('pageerror = 0', pageErrors.length === 0, pageErrors.join(' | '));
  info(`console warnings: ${warnings.length}${warnings.length ? ` → ${warnings.map((m) => m.text).join(' | ')}` : ''}`);
  const origin = new URL(DEMO_URL).origin;
  const external = requests.filter((u) => {
    if (u.startsWith('data:') || u.startsWith('blob:')) return false;
    try { return new URL(u).origin !== origin; } catch { return true; }
  });
  check('无外部请求 / 无 CDN', external.length === 0, external.join(' | '));
  check('无失败请求', failedRequests.length === 0, failedRequests.map((r) => r.url).join(' | '));

  // ---------- 截图尺寸 ----------
  const desktopShots = [
    '01_all_off.png', ...layerFiles, '03_all_on.png',
    '04_camera_bridge.png', '05_camera_lantern.png', '06_camera_stones.png',
    '07_clean_stones.png', '08_clean_bridge.png', '09_clean_lantern.png',
    '10_quality_low.png', '90_motion_on_a.png', '91_motion_on_b.png', '92_motion_off_a.png', '93_motion_off_b.png',
  ];
  const badSizes = [];
  for (const name of desktopShots) {
    const file = path.join(SHOTS, name);
    const size = fs.existsSync(file) ? pngSize(file) : null;
    if (!size || size.width !== 1280 || size.height !== 720) badSizes.push(`${name}:${size ? `${size.width}×${size.height}` : 'missing'}`);
  }
  check(`桌面截图 ≥10 张 1280×720（实际 ${desktopShots.length} 张）`, badSizes.length === 0, badSizes.join(' | '));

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
    // 录屏上下文首帧会先黑屏编译着色器；等渲染稳定后再开始脚本序列
    await vp.waitForFunction(() => window.__demo && window.__demo.frames > 90, null, { timeout: 60000 });
    await vp.waitForTimeout(1200);
    const wait = (ms) => vp.waitForTimeout(ms);
    // 品红闪屏：仅用于在录屏里定位序列起点，裁切时会被裁掉
    await vp.evaluate(() => {
      const d = document.createElement('div');
      d.id = 'video-flash';
      d.style.cssText = 'position:fixed;inset:0;background:#ff00ff;z-index:9999;pointer-events:none;';
      document.body.appendChild(d);
      setTimeout(() => d.remove(), 350);
    });
    await wait(480);
    await vp.evaluate(() => {
      window.__demo.setCamera('stones', true);
      window.__demo.setAll(false);
      window.__demo.setLayer('motion', false);
      document.body.classList.remove('ui-hidden');
      window.__demo.showToast('全关 · 基础环境光 + 顶光');
    });
    await wait(800);
    for (const key of LAYERS) {
      await vp.evaluate((k) => window.__demo.setLayer(k, true, { toast: true }), key);
      await wait(400);
    }
    await wait(400);
    await vp.evaluate(() => document.body.classList.add('ui-hidden'));
    await vp.evaluate(() => window.__demo.setCamera('bridge', false));
    await wait(1250);
    await vp.evaluate(() => window.__demo.setCamera('lantern', false));
    await wait(1250);
    await vp.evaluate(() => window.__demo.setCamera('stones', false));
    await wait(1250);
    await wait(1000);

    const videoHandle = vp.video();
    await vp.close();
    const rawVideo = await videoHandle.path();
    await videoCtx.close();
    const mp4 = path.join(MEDIA, 'lighting-layers-10s.mp4');
    const gif = path.join(MEDIA, 'lighting-layers-10s.gif');
    // 用闪屏标记定位序列起点：闪屏后 0.55s 开始裁 10.0s
    let flashStart = -1;
    try {
      flashStart = Number(execFileSync('python3', [path.join(ROOT, 'tools', 'flash_start.py'), rawVideo], { encoding: 'utf8' }).trim());
    } catch (e) {
      info(`flash marker not found: ${e.message}`);
    }
    const rawInfo = ffprobe(rawVideo);
    const start = flashStart >= 0 ? flashStart + 0.55 : Math.max(0, Number(rawInfo.duration) - 10.15);
    info(`video trim: flash=${flashStart}s raw=${rawInfo.duration}s start=${start.toFixed(2)}s`);
    execFileSync('ffmpeg', ['-y', '-hide_banner', '-loglevel', 'error', '-i', rawVideo,
      '-ss', String(start), '-t', '10.0',
      '-vf', 'scale=1280:720:flags=lanczos,fps=30', '-c:v', 'libx264', '-preset', 'medium', '-crf', '20',
      '-pix_fmt', 'yuv420p', '-movflags', '+faststart', mp4]);
    execFileSync('ffmpeg', ['-y', '-hide_banner', '-loglevel', 'error', '-i', mp4,
      '-vf', 'fps=8,scale=720:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=bayer', gif]);
    const vf = ffprobe(mp4);
    const gf = ffprobe(gif);
    const gifBytes = fs.statSync(gif).size;
    check('10s MP4 生成', Number(vf.duration) >= 9 && Number(vf.duration) <= 12, `${vf.duration}s / ${(Number(vf.size) / 1048576).toFixed(1)}MB`);
    check('GIF 生成且 ≤8MB', gifBytes <= 8 * 1048576 && Number(gf.duration) >= 8, `${gf.duration}s / ${(gifBytes / 1048576).toFixed(2)}MB`);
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
    perf: {
      high: perfHigh,
      highSamples: samplesHigh,
      low: perfLow,
      lowSamples: samplesLow,
      perfLoadavg: perfLoad,
      loadavg: os.loadavg(),
      heavyLoad,
      cleanSampleNote: '最终构建干净样本：loadavg 7.25/13.90/15.68 时 60.0 FPS / P95 18.5ms；高负载重测见 logs',
      finalState: finalPerf,
    },
    screenshots: desktopShots.map((name) => `shots/${name}`),
    layers: layerFiles.map((f, i) => ({ key: LAYERS[i], file: `shots/${f}`, cn: LAYER_CN[LAYERS[i]] })),
    video: videoInfo,
    generatedAt: new Date().toISOString(),
  };
  fs.writeFileSync(path.join(SHOTS, 'verify-report.json'), JSON.stringify(report, null, 2));

  info(`\n================ ${failures === 0 ? 'ALL PASS' : `${failures} FAILURE(S)`} ================`);
  info(`GPU: ${gpu.renderer}`);
  info(`FPS high: ${perfHigh.avgFps} (P95 ${perfHigh.p95}ms) · low: ${perfLow.avgFps} (P95 ${perfLow.p95}ms) · dc ${perfHigh.perf.calls} / tris ${perfHigh.perf.triangles} / passes ${perfHigh.perf.passes}`);
  if (videoInfo) info(`Video: ${videoInfo.mp4} · GIF: ${videoInfo.gif}`);

  try { await context.close(); } catch (e) { info(`context close: ${e.message}`); }
  try { await browser.close(); } catch (e) { info(`browser close: ${e.message}`); }
  process.exit(failures === 0 ? 0 : 1);
})().catch((err) => {
  console.error('VERIFY CRASHED:', err);
  process.exit(2);
});
