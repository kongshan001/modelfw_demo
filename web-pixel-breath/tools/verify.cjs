#!/usr/bin/env node
/*
 * 像素呼吸实验室 · 验收脚本
 * - 本地 http.server + Playwright Chromium
 * - 0 console error/warning、0 pageerror、0 外部请求
 * - 交互断言、9 张 1280×720 截图、10s MP4 + GIF、性能采样
 *
 * 用法：
 *   node tools/verify.cjs                 # 真实 GPU headful（默认）
 *   HEADLESS=1 node tools/verify.cjs      # 无显示环境；性能结论不适用
 */
const { chromium } = require('playwright');
const { spawn, spawnSync } = require('child_process');
const fs = require('fs');
const path = require('path');
const http = require('http');
const os = require('os');

const ROOT = path.resolve(__dirname, '..');
const SHOTS = path.join(ROOT, 'shots');
const MEDIA = path.join(ROOT, 'media');
const PORT = Number(process.env.PORT || 8781);
const BASE = `http://127.0.0.1:${PORT}`;
const HEADLESS = process.env.HEADLESS === '1' || process.env.HEADLESS === 'true';
const results = [];
const consoleErrors = [];
const consoleWarnings = [];
const pageErrors = [];
const requests = [];
const failedRequests = [];

function check(name, ok, detail = '') {
  results.push({ name, ok: !!ok, detail });
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail ? ' · ' + detail : ''}`);
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function pngSize(buf) {
  if (!buf || buf.length < 24) return null;
  return { width: buf.readUInt32BE(16), height: buf.readUInt32BE(20) };
}

function external(url) {
  if (url.startsWith('data:') || url.startsWith('blob:')) return false;
  try {
    const u = new URL(url);
    return !(u.hostname === '127.0.0.1' || u.hostname === 'localhost');
  } catch {
    return true;
  }
}

async function waitServer(retries = 50) {
  for (let i = 0; i < retries; i++) {
    const ok = await new Promise((resolve) => {
      const req = http.get(BASE + '/index.html', (res) => {
        res.resume();
        resolve(res.statusCode === 200);
      });
      req.on('error', () => resolve(false));
      req.setTimeout(400, () => {
        req.destroy();
        resolve(false);
      });
    });
    if (ok) return true;
    await sleep(100);
  }
  return false;
}

function attach(page) {
  page.on('console', (m) => {
    if (m.type() === 'error') consoleErrors.push(m.text());
    else if (m.type() === 'warning') consoleWarnings.push(m.text());
  });
  page.on('pageerror', (e) => pageErrors.push(e.message));
  page.on('request', (req) => requests.push(req.url()));
  page.on('requestfailed', (req) => failedRequests.push(`${req.url()} :: ${req.failure()?.errorText}`));
}

async function main() {
  fs.mkdirSync(SHOTS, { recursive: true });
  fs.mkdirSync(MEDIA, { recursive: true });

  const server = spawn('python3', ['-m', 'http.server', String(PORT), '--bind', '127.0.0.1'], {
    cwd: ROOT,
    stdio: 'ignore',
  });
  const cleanup = () => {
    try {
      server.kill('SIGTERM');
    } catch {}
  };

  try {
    const up = await waitServer();
    check('本地静态服务器启动', up, BASE);
    if (!up) throw new Error('http.server 未启动');

    const browser = await chromium.launch({
      headless: HEADLESS,
      args: HEADLESS
        ? []
        : [
            '--disable-gpu-vsync',
            '--disable-background-timer-throttling',
            '--disable-backgrounding-occluded-windows',
            '--disable-renderer-backgrounding',
            '--disable-features=CalculateNativeWinOcclusion',
            '--window-size=1280,780',
            '--window-position=40,40',
          ],
    });

    // ---------- 交互 / 性能 / 截图 ----------
    const ctx = await browser.newContext({
      viewport: { width: 1280, height: 720 },
      deviceScaleFactor: 1,
    });
    const page = await ctx.newPage();
    attach(page);
    await page.goto(BASE + '/index.html', { waitUntil: 'load' });
    await page.bringToFront();
    await page.waitForFunction(() => window.__demo && window.__demo.ready, null, { timeout: 20000 });
    await sleep(900);
    const load0 = os.loadavg();

    const initial = await page.evaluate(() => window.__demo.getState());
    check('初始状态为待机、未暂停', initial.pose === 'idle' && !initial.paused, JSON.stringify({ pose: initial.pose, paused: initial.paused }));
    check('分段数默认 8', initial.segments === 8, String(initial.segments));

    // 性能（截图与录屏之前测）
    const perfIdle = await page.evaluate(() => window.__demo.measure(3000));
    check('性能采样返回帧数', perfIdle.frames > 60, JSON.stringify(perfIdle));
    if (!HEADLESS) {
      check('真实 GPU：平均 ≥55 FPS', perfIdle.fps >= 55, `${perfIdle.fps} FPS`);
      check('真实 GPU：P95 ≤22 ms', perfIdle.p95Ms <= 22, `${perfIdle.p95Ms} ms`);
    } else {
      check('HEADLESS 性能仅记录（不作放行）', true, `${perfIdle.fps} FPS · ${perfIdle.p95Ms} ms`);
    }

    // 暂停/播放
    await page.click('#pauseBtn');
    await sleep(250);
    let st = await page.evaluate(() => window.__demo.getState());
    check('暂停按钮生效', st.paused === true, 'paused=true');
    await page.click('#pauseBtn');
    await sleep(250);
    st = await page.evaluate(() => window.__demo.getState());
    check('播放按钮恢复', st.paused === false, 'paused=false');

    // 姿势
    await page.click('[data-pose="run"]');
    await sleep(500);
    st = await page.evaluate(() => window.__demo.getState());
    check('奔跑姿势切换', st.pose === 'run', st.pose);
    await page.click('[data-pose="idle"]');
    await sleep(300);

    // 滑杆（真实 input 事件）
    const amp = await page.locator('#amplitude').evaluate((el) => {
      el.value = '1.5';
      el.dispatchEvent(new Event('input', { bubbles: true }));
      return { v: window.__demo.rig.params.amplitude, out: document.getElementById('amplitudeV').textContent };
    });
    check('振幅滑杆联动', amp.v === 1.5 && amp.out === '1.50×', JSON.stringify(amp));
    await page.evaluate(() => window.__demo.setParam('amplitude', 1));

    // 调试 / 对照
    await page.click('#debugBtn');
    await sleep(250);
    st = await page.evaluate(() => window.__demo.getState());
    check('调试视图开关', st.debug === true, 'debug=true');
    await page.click('#debugBtn');
    await page.click('#compareBtn');
    await sleep(400);
    st = await page.evaluate(() => window.__demo.getState());
    check('左静 / 右动对照开关', st.compare === true, 'compare=true');
    await page.click('#compareBtn');
    await sleep(300);

    // 键盘（先移除焦点，避免空格触发按钮）
    await page.evaluate(() => document.activeElement && document.activeElement.blur());
    await page.keyboard.press('2');
    await sleep(250);
    st = await page.evaluate(() => window.__demo.getState());
    check('键盘 2 切换奔跑', st.pose === 'run', st.pose);
    await page.keyboard.press('Space');
    await sleep(250);
    st = await page.evaluate(() => window.__demo.getState());
    check('空格暂停', st.paused === true, 'paused=true');
    await page.keyboard.press('Space');
    await page.keyboard.press('r');
    await sleep(500);
    st = await page.evaluate(() => window.__demo.getState());
    check('R 重置回待机 / 默认参数', st.pose === 'idle' && st.params.amplitude === 1 && st.params.tailDepth === 0.6, JSON.stringify(st.params));

    // 鼠标拖拽（真实指针）
    await page.mouse.move(760, 300);
    await page.mouse.down();
    for (let i = 0; i < 12; i++) {
      await page.mouse.move(760 + i * 10, 300 - i * 8);
      await sleep(22);
    }
    await sleep(450);
    st = await page.evaluate(() => window.__demo.getState());
    check('鼠标拖拽产生弹簧目标', st.dragging === true && st.aim > 0.6 && st.lift > 0.5, JSON.stringify({ aim: +st.aim.toFixed(2), lift: +st.lift.toFixed(2) }));
    const dragShot = await page.screenshot({ path: path.join(SHOTS, '05_drag.png') });
    check('截图 05_drag 1280×720', pngSize(dragShot)?.width === 1280 && pngSize(dragShot)?.height === 720, JSON.stringify(pngSize(dragShot)));
    await page.mouse.up();
    await sleep(700);
    st = await page.evaluate(() => window.__demo.getState());
    check('松手后拖拽结束', st.dragging === false, 'dragging=false');

    // 挥击
    await page.evaluate(() => window.__demo.reset());
    await sleep(350);
    await page.click('[data-pose="attack"]');
    await page.waitForFunction(() => {
      const s = window.__demo.getState();
      return s.attackActive && s.attackT >= 0.55;
    }, null, { timeout: 3000 });
    const attackShot = await page.screenshot({ path: path.join(SHOTS, '04_attack.png') });
    check('截图 04_attack 1280×720', pngSize(attackShot)?.width === 1280 && pngSize(attackShot)?.height === 720, JSON.stringify(pngSize(attackShot)));
    await sleep(1400);
    st = await page.evaluate(() => window.__demo.getState());
    check('挥击结束回到待机', st.attackActive === false, 'attackActive=false');

    // 重置 + 截图：待机（等尾巴在后）
    await page.evaluate(() => window.__demo.reset());
    await page.waitForFunction(() => window.__demo.getState().tailLayer === 'back', null, { timeout: 8000 });
    await sleep(300);
    let shot = await page.screenshot({ path: path.join(SHOTS, '01_idle.png') });
    check('截图 01_idle 1280×720', pngSize(shot)?.width === 1280 && pngSize(shot)?.height === 720, JSON.stringify(pngSize(shot)));

    // 奔跑
    await page.click('[data-pose="run"]');
    await sleep(1700);
    shot = await page.screenshot({ path: path.join(SHOTS, '03_run.png') });
    check('截图 03_run 1280×720', pngSize(shot)?.width === 1280 && pngSize(shot)?.height === 720, JSON.stringify(pngSize(shot)));
    await page.click('[data-pose="idle"]');
    await sleep(400);

    // 对照
    await page.click('#compareBtn');
    await sleep(700);
    shot = await page.screenshot({ path: path.join(SHOTS, '02_compare.png') });
    check('截图 02_compare 1280×720', pngSize(shot)?.width === 1280 && pngSize(shot)?.height === 720, JSON.stringify(pngSize(shot)));
    await page.click('#compareBtn');
    await sleep(300);

    // 尾巴前 / 后层（加大深度，等待自然相位）
    await page.evaluate(() => {
      window.__demo.reset();
      window.__demo.setParam('tailDepth', 1);
      window.__demo.setParam('frequency', 0.2);
    });
    await page.waitForFunction(() => window.__demo.getState().tailLayer === 'front', null, { timeout: 8000 });
    await sleep(280);
    shot = await page.screenshot({ path: path.join(SHOTS, '06_tail_front.png') });
    check('截图 06_tail_front 1280×720', pngSize(shot)?.width === 1280 && pngSize(shot)?.height === 720, JSON.stringify(pngSize(shot)));
    const frontState = await page.evaluate(() => window.__demo.getState());
    check('尾巴前层状态被记录', frontState.tailLayer === 'front', `z=${frontState.tailZ.toFixed(2)}`);
    await page.waitForFunction(() => window.__demo.getState().tailLayer === 'back', null, { timeout: 12000 });
    await sleep(280);
    shot = await page.screenshot({ path: path.join(SHOTS, '07_tail_back.png') });
    check('截图 07_tail_back 1280×720', pngSize(shot)?.width === 1280 && pngSize(shot)?.height === 720, JSON.stringify(pngSize(shot)));
    const backState = await page.evaluate(() => window.__demo.getState());
    check('尾巴后层状态被记录', backState.tailLayer === 'back', `z=${backState.tailZ.toFixed(2)}`);

    // 极端参数
    await page.evaluate(() => {
      window.__demo.reset();
      const set = (id, v) => {
        const el = document.getElementById(id);
        el.value = String(v);
        el.dispatchEvent(new Event('input', { bubbles: true }));
      };
      set('stiffness', 0.9);
      set('damping', 0.12);
      set('segments', 5);
      set('amplitude', 1.6);
      set('frequency', 0.8);
      set('tailDepth', 0.9);
      set('inertia', 1.6);
      set('zThreshold', 0.06);
      window.__demo.setPose('run');
    });
    await sleep(1300);
    st = await page.evaluate(() => window.__demo.getState());
    check('极端参数生效', st.params.segments === 5 && st.params.stiffness === 0.9 && st.params.inertia === 1.6, JSON.stringify(st.params));
    shot = await page.screenshot({ path: path.join(SHOTS, '08_params.png') });
    check('截图 08_params 1280×720', pngSize(shot)?.width === 1280 && pngSize(shot)?.height === 720, JSON.stringify(pngSize(shot)));

    // 调试视图
    await page.evaluate(() => {
      window.__demo.reset();
      window.__demo.setDebug(true);
      window.__demo.setParam('tailDepth', 0.9);
    });
    await page.waitForFunction(() => window.__demo.getState().tailLayer === 'front', null, { timeout: 8000 });
    await sleep(250);
    shot = await page.screenshot({ path: path.join(SHOTS, '09_debug.png') });
    check('截图 09_debug 1280×720', pngSize(shot)?.width === 1280 && pngSize(shot)?.height === 720, JSON.stringify(pngSize(shot)));
    await page.evaluate(() => window.__demo.setDebug(false));

    // 对照模式性能（最重）
    await page.evaluate(() => window.__demo.setCompare(true));
    await sleep(400);
    const perfCompare = await page.evaluate(() => window.__demo.measure(2500));
    check('对照模式性能采样', perfCompare.frames > 40, JSON.stringify(perfCompare));
    await page.evaluate(() => window.__demo.setCompare(false));

    // 网络 / 控制台
    const externals = requests.filter(external);
    check('0 外部请求', externals.length === 0, externals.slice(0, 4).join(' | ') || 'none');
    check('0 失败请求', failedRequests.length === 0, failedRequests.slice(0, 3).join(' | ') || 'none');
    check('0 console error', consoleErrors.length === 0, consoleErrors.slice(0, 4).join(' | ') || 'none');
    check('0 console warning', consoleWarnings.length === 0, consoleWarnings.slice(0, 4).join(' | ') || 'none');
    check('0 pageerror', pageErrors.length === 0, pageErrors.slice(0, 4).join(' | ') || 'none');

    await ctx.close();

    // ---------- 10s 录屏 ----------
    const videoCtx = await browser.newContext({
      viewport: { width: 1280, height: 720 },
      deviceScaleFactor: 1,
      recordVideo: { dir: path.join(MEDIA, '_raw'), size: { width: 1280, height: 720 } },
    });
    const vp = await videoCtx.newPage();
    attach(vp);
    await vp.goto(BASE + '/index.html', { waitUntil: 'load' });
    await vp.waitForFunction(() => window.__demo && window.__demo.ready, null, { timeout: 20000 });
    await sleep(700);
    await sleep(1200); // idle
    await vp.click('[data-pose="run"]');
    await sleep(2100); // run
    await vp.click('[data-pose="idle"]');
    await sleep(250);
    await vp.click('[data-pose="attack"]');
    await sleep(1500); // attack
    // drag
    await vp.mouse.move(760, 300);
    await vp.mouse.down();
    for (let i = 0; i < 12; i++) {
      await vp.mouse.move(760 + i * 11, 300 - i * 8);
      await sleep(28);
    }
    await sleep(650);
    await vp.mouse.up();
    await sleep(450);
    // compare
    await vp.click('#compareBtn');
    await sleep(1900);
    await vp.click('#compareBtn');
    await sleep(250);
    // debug + tail front
    await vp.evaluate(() => {
      window.__demo.setDebug(true);
      window.__demo.setParam('tailDepth', 1);
    });
    await sleep(1200);
    await vp.evaluate(() => window.__demo.setDebug(false));
    const video = vp.video();
    await videoCtx.close();
    const rawPath = video ? await video.path() : null;
    check('Playwright 录屏文件生成', !!rawPath && fs.existsSync(rawPath), rawPath || 'no video');

    if (rawPath && fs.existsSync(rawPath)) {
      const mp4 = path.join(MEDIA, 'pixel-sway-10s.mp4');
      const gif = path.join(MEDIA, 'pixel-sway-10s.gif');
      const ff1 = spawnSync('ffmpeg', [
        '-y', '-ss', '2.0', '-i', rawPath, '-t', '10.2',
        '-vf', 'fps=30,format=yuv420p',
        '-c:v', 'libx264', '-preset', 'medium', '-crf', '20',
        '-movflags', '+faststart', mp4,
      ], { stdio: 'ignore' });
      check('MP4 转码', ff1.status === 0 && fs.existsSync(mp4), mp4);
      const ff2 = spawnSync('ffmpeg', [
        '-y', '-i', mp4,
        '-vf', 'fps=10,scale=820:-1:flags=neighbor,split[a][b];[a]palettegen=max_colors=160:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=3',
        gif,
      ], { stdio: 'ignore' });
      check('GIF 转码', ff2.status === 0 && fs.existsSync(gif), gif);
      if (fs.existsSync(gif)) {
        const mb = fs.statSync(gif).size / 1024 / 1024;
        check('GIF ≤ 8 MB', mb <= 8, `${mb.toFixed(2)} MB`);
      }
      if (fs.existsSync(mp4)) {
        const probe = spawnSync('ffprobe', ['-v', 'error', '-show_entries', 'format=duration', '-of', 'default=nw=1:nk=1', mp4], { encoding: 'utf8' });
        const dur = Number((probe.stdout || '').trim());
        check('MP4 时长 ≥ 9 s', dur >= 9, `${dur.toFixed(2)} s`);
      }
    }

    check('录屏期间 0 console error', consoleErrors.length === 0, consoleErrors.slice(0, 4).join(' | ') || 'none');
    check('录屏期间 0 console warning', consoleWarnings.length === 0, consoleWarnings.slice(0, 4).join(' | ') || 'none');
    check('录屏期间 0 pageerror', pageErrors.length === 0, pageErrors.slice(0, 4).join(' | ') || 'none');
    check('录屏期间 0 外部请求', requests.filter(external).length === 0, requests.filter(external).slice(0, 3).join(' | ') || 'none');

    await browser.close();

    const failed = results.filter((r) => !r.ok);
    const report = {
      task: 'T-20261204-006',
      project: 'web-pixel-breath',
      generatedAt: new Date().toISOString(),
      mode: HEADLESS ? 'headless (SwiftShader/CPU; perf not representative)' : 'headful Chromium (real GPU)',
      viewport: '1280x720',
      loadavg: load0,
      loadavgAfter: os.loadavg(),
      perfIdle,
      perfCompare,
      initial,
      finalParams: st.params,
      passes: results.length - failed.length,
      fails: failed.length,
      results,
      consoleErrors,
      consoleWarnings,
      pageErrors,
      requestCount: requests.length,
      externalRequests: requests.filter(external),
      failedRequests,
      screenshots: fs.readdirSync(SHOTS).filter((f) => /^\d\d_.*\.png$/.test(f)).sort(),
      media: fs.existsSync(MEDIA) ? fs.readdirSync(MEDIA).filter((f) => /\.(mp4|gif)$/.test(f)).sort() : [],
    };
    fs.writeFileSync(path.join(SHOTS, 'verify-report.json'), JSON.stringify(report, null, 2));
    console.log(`\n${failed.length === 0 ? 'VERIFY_OK' : 'VERIFY_FAIL'} ${results.length - failed.length}/${results.length}`);
    cleanup();
    process.exit(failed.length === 0 ? 0 : 1);
  } catch (err) {
    console.error('VERIFY_FATAL', err);
    cleanup();
    const failed = results.filter((r) => !r.ok);
    const report = {
      task: 'T-20261204-006',
      project: 'web-pixel-breath',
      generatedAt: new Date().toISOString(),
      mode: HEADLESS ? 'headless' : 'headful',
      fatal: err.message,
      passes: results.length - failed.length,
      fails: failed.length,
      results,
      consoleErrors,
      consoleWarnings,
      pageErrors,
      externalRequests: requests.filter(external),
      failedRequests,
    };
    fs.writeFileSync(path.join(SHOTS, 'verify-report.json'), JSON.stringify(report, null, 2));
    process.exit(1);
  }
}

main();
