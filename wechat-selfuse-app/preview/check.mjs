/**
 * 预览页浏览器验收：
 * - 390×844 Chromium，0 console error / 0 pageerror / 0 外部请求
 * - 截图：台账首屏、记录列表、未授权状态
 * - 交互：新增 → 汇总/列表更新；删除 → 记录移除；重置
 * - 录屏：docs/shots/preview-demo.webm（供 ffmpeg 转 GIF）
 *
 * 运行：node preview/check.mjs
 * 依赖：Playwright（本机 /Users/ks_128/node_modules 或全局安装）
 */
import { chromium } from 'playwright';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import fs from 'node:fs';
import os from 'node:os';

const here = path.dirname(fileURLToPath(import.meta.url));
const project = path.resolve(here, '..');
const shotsDir = path.join(project, 'docs', 'shots');
const videoDir = path.join(os.tmpdir(), 'wechat-selfuse-preview-video');
const pageUrl = 'file://' + path.join(here, 'index.html') + '?shot=' + Date.now();
const authUrl = 'file://' + path.join(here, 'index.html') + '?state=unauth&shot=' + Date.now();

fs.mkdirSync(shotsDir, { recursive: true });
fs.rmSync(videoDir, { recursive: true, force: true });
fs.mkdirSync(videoDir, { recursive: true });

const rel = (p) => path.relative(project, p);

const result = {
  viewport: '390x844',
  consoleErrors: [],
  pageErrors: [],
  requestFailures: [],
  externalRequests: [],
  assertions: [],
  screenshots: [],
  video: null
};

function attach(page, label) {
  page.on('console', (msg) => {
    if (msg.type() === 'error') result.consoleErrors.push(label + ': ' + msg.text());
  });
  page.on('pageerror', (err) => {
    result.pageErrors.push(label + ': ' + err.message);
  });
  page.on('requestfailed', (req) => {
    result.requestFailures.push(label + ': ' + req.url() + ' :: ' + (req.failure() ? req.failure().errorText : 'unknown'));
  });
  page.on('request', (req) => {
    const url = req.url();
    if (!url.startsWith('file://') && !url.startsWith('data:')) {
      result.externalRequests.push(label + ': ' + url);
    }
  });
}

function assertEqual(name, actual, expected) {
  const ok = actual === expected;
  result.assertions.push({ name, ok, actual, expected });
  if (!ok) {
    throw new Error('ASSERT FAIL ' + name + ' actual=' + JSON.stringify(actual) + ' expected=' + JSON.stringify(expected));
  }
}

const browser = await chromium.launch();

/* ---------- 静态截图 + 交互断言 ---------- */
const context = await browser.newContext({
  viewport: { width: 390, height: 844 },
  deviceScaleFactor: 1
});
const page = await context.newPage();
attach(page, 'main');
await page.goto(pageUrl, { waitUntil: 'load' });
await page.waitForTimeout(1000);

assertEqual('初始收入汇总', await page.textContent('#sumIncome'), '¥4,800.00');
assertEqual('初始支出汇总', await page.textContent('#sumExpense'), '¥167.00');
assertEqual('初始分成汇总', await page.textContent('#sumShare'), '¥1,250.00');
assertEqual('初始结余', await page.textContent('#sumBalance'), '¥5,883.00');
assertEqual('初始笔数', await page.textContent('#count'), '共 5 笔');
const todayLocal = await page.evaluate(() => {
  const d = new Date();
  const p = (n) => (n < 10 ? '0' + n : String(n));
  return d.getFullYear() + '-' + p(d.getMonth() + 1) + '-' + p(d.getDate());
});
assertEqual('默认日期', await page.inputValue('#date'), todayLocal);

const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
assertEqual('无横向溢出', overflow, 0);

const shot1 = path.join(shotsDir, 'preview-ledger-390.png');
await page.screenshot({ path: shot1 });
result.screenshots.push(rel(shot1));

await page.evaluate(() => {
  const target = document.querySelector('.list-head');
  if (target) window.scrollTo(0, target.getBoundingClientRect().top + window.scrollY - 8);
});
await page.waitForTimeout(350);
const shot2 = path.join(shotsDir, 'preview-records-390.png');
await page.screenshot({ path: shot2 });
result.screenshots.push(rel(shot2));

// 新增
await page.evaluate(() => window.scrollTo(0, 0));
await page.fill('#title', '测试收入');
await page.fill('#amount', '123.45');
await page.fill('#note', '自动化验收');
await page.click('#saveBtn');
await page.waitForTimeout(400);
assertEqual('新增后首条标题', await page.textContent('.record .record-title'), '测试收入');
assertEqual('新增后收入汇总', await page.textContent('#sumIncome'), '¥4,923.45');
assertEqual('新增后笔数', await page.textContent('#count'), '共 6 笔');

// 删除（自定义确认框）
await page.click('.record .delete');
await page.waitForSelector('#modal:not([hidden])');
assertEqual('删除弹窗文案', await page.textContent('#modalText'), '「测试收入」删除后不可恢复。');
await page.click('#confirmDelete');
await page.waitForTimeout(350);
assertEqual('删除后笔数', await page.textContent('#count'), '共 5 笔');
assertEqual('删除后首条标题', await page.textContent('.record .record-title'), '项目尾款');

// 重置
await page.click('#resetBtn');
await page.waitForTimeout(250);
assertEqual('重置后收入', await page.textContent('#sumIncome'), '¥4,800.00');

// 未授权状态
const authPage = await context.newPage();
attach(authPage, 'auth');
await authPage.goto(authUrl, { waitUntil: 'load' });
await authPage.waitForTimeout(800);
assertEqual('未授权卡片可见', await authPage.isVisible('#authCard'), true);
assertEqual('未授权时隐藏台账', await authPage.isHidden('#main'), true);
const openidText = await authPage.textContent('.openid-value');
assertEqual('展示 openid', openidText.length > 10, true);
const shot3 = path.join(shotsDir, 'preview-auth-390.png');
await authPage.screenshot({ path: shot3 });
result.screenshots.push(rel(shot3));
await authPage.close();
await context.close();

/* ---------- 交互录屏（供 GIF） ---------- */
const videoContext = await browser.newContext({
  viewport: { width: 390, height: 844 },
  deviceScaleFactor: 1,
  recordVideo: { dir: videoDir, size: { width: 390, height: 844 } }
});
const videoPage = await videoContext.newPage();
attach(videoPage, 'video');
await videoPage.goto(pageUrl, { waitUntil: 'load' });
await videoPage.waitForTimeout(600);

await videoPage.click('#title');
await videoPage.keyboard.type('季度分成', { delay: 45 });
await videoPage.click('#amount');
await videoPage.keyboard.type('860.00', { delay: 55 });
await videoPage.waitForTimeout(350);
await videoPage.click('#saveBtn');
await videoPage.waitForTimeout(800);

await videoPage.evaluate(() => {
  const target = document.querySelector('.list-head');
  if (target) window.scrollTo({ top: target.getBoundingClientRect().top + window.scrollY - 8, behavior: 'smooth' });
});
await videoPage.waitForTimeout(900);

await videoPage.click('.record .delete');
await videoPage.waitForTimeout(900);
await videoPage.click('#confirmDelete');
await videoPage.waitForTimeout(900);

await videoPage.evaluate(() => window.scrollTo({ top: 0, behavior: 'smooth' }));
await videoPage.waitForTimeout(800);

const video = videoPage.video();
await videoContext.close();
const rawVideo = await video.path();
const finalVideo = path.join(shotsDir, 'preview-demo.webm');
fs.copyFileSync(rawVideo, finalVideo);
fs.rmSync(videoDir, { recursive: true, force: true });
result.video = rel(finalVideo);
await browser.close();

const hasErrors =
  result.consoleErrors.length +
  result.pageErrors.length +
  result.requestFailures.length +
  result.externalRequests.length;

fs.writeFileSync(
  path.join(shotsDir, 'preview-check.json'),
  JSON.stringify(result, null, 2) + '\n'
);

if (hasErrors > 0) {
  console.error('PREVIEW_CHECK_FAILED');
  console.error(JSON.stringify(result, null, 2));
  process.exit(1);
}

console.log('PREVIEW_CHECK_OK assertions=' + result.assertions.length + ' screenshots=' + result.screenshots.length);
console.log('video=' + result.video);
