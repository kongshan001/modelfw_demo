#!/usr/bin/env node
/*
 * 像素呼吸实验室 · 干净进程性能采样
 * - headful Chromium（真实 GPU），反后台节流参数
 * - 预热后测 5s 待机 + 5s 对照（最重）
 * - 记录 loadavg、UA、DPR、ops；结果写 shots/perf.json
 * 用法：node tools/perf.cjs
 */
const { chromium } = require('playwright');
const { spawn } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');
const http = require('http');

const ROOT = path.resolve(__dirname, '..');
const PORT = Number(process.env.PORT || 8782);
const BASE = `http://127.0.0.1:${PORT}`;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function waitServer(retries = 60) {
  return new Promise(async (resolve) => {
    for (let i = 0; i < retries; i++) {
      const ok = await new Promise((done) => {
        const req = http.get(BASE + '/index.html', (res) => {
          res.resume();
          done(res.statusCode === 200);
        });
        req.on('error', () => done(false));
        req.setTimeout(400, () => {
          req.destroy();
          done(false);
        });
      });
      if (ok) return resolve(true);
      await sleep(100);
    }
    resolve(false);
  });
}

(async () => {
  const loadBefore = os.loadavg();
  const server = spawn('python3', ['-m', 'http.server', String(PORT), '--bind', '127.0.0.1'], {
    cwd: ROOT,
    stdio: 'ignore',
  });
  let exitCode = 0;
  try {
    const up = await waitServer();
    if (!up) throw new Error('静态服务器未启动');
    const browser = await chromium.launch({
      headless: false,
      args: [
        '--disable-gpu-vsync',
        '--disable-background-timer-throttling',
        '--disable-backgrounding-occluded-windows',
        '--disable-renderer-backgrounding',
        '--disable-features=CalculateNativeWinOcclusion',
        '--window-size=1280,780',
        '--window-position=40,40',
      ],
    });
    const page = await browser.newPage({ viewport: { width: 1280, height: 720 }, deviceScaleFactor: 1 });
    const errors = [];
    page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
    page.on('console', (m) => {
      if (m.type() === 'error' || m.type() === 'warning') errors.push(m.type() + ': ' + m.text());
    });
    await page.goto(BASE + '/index.html', { waitUntil: 'load' });
    await page.bringToFront();
    await page.waitForFunction(() => window.__demo && window.__demo.ready, null, { timeout: 20000 });
    await sleep(1500); // 预热
    const env = await page.evaluate(() => ({
      ua: navigator.userAgent,
      dpr: window.devicePixelRatio,
      cores: navigator.hardwareConcurrency,
      screen: [screen.width, screen.height],
      canvas: [document.getElementById('scene').width, document.getElementById('scene').height],
    }));
    const idle = await page.evaluate(() => window.__demo.measure(5000));
    const idleState = await page.evaluate(() => window.__demo.getState());
    await page.evaluate(() => window.__demo.setCompare(true));
    await sleep(500);
    const compare = await page.evaluate(() => window.__demo.measure(5000));
    const compareState = await page.evaluate(() => window.__demo.getState());
    const loadAfter = os.loadavg();
    const out = {
      task: 'T-20261204-006',
      project: 'web-pixel-breath',
      generatedAt: new Date().toISOString(),
      mode: 'headful Chromium / real GPU / vsync disabled / anti-throttling flags',
      env,
      loadavg: { before: loadBefore, after: loadAfter },
      idle,
      compare,
      idleOps: idleState.ops,
      compareOps: compareState.ops,
      errors,
    };
    fs.mkdirSync(path.join(ROOT, 'shots'), { recursive: true });
    fs.writeFileSync(path.join(ROOT, 'shots', 'perf.json'), JSON.stringify(out, null, 2));
    console.log(JSON.stringify(out, null, 2));
    exitCode = errors.length === 0 ? 0 : 1;
    await browser.close();
  } catch (e) {
    console.error('PERF_FATAL', e);
    exitCode = 1;
  } finally {
    try {
      server.kill('SIGTERM');
    } catch {}
  }
  process.exit(exitCode);
})();
