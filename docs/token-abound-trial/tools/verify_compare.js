// T-20261216-006：compare.html 本地自检（file:// 打开；0 console error / 0 pageerror / 0 外部请求 / 1440 与 390 无横向溢出）
// 用法：node tools/verify_compare.js
const { chromium } = require("playwright");
const path = require("path");
const fs = require("fs");

(async () => {
  const root = path.resolve(__dirname, "..");
  const shots = path.join(root, "shots");
  fs.mkdirSync(shots, { recursive: true });
  const url = "file://" + path.join(root, "compare.html");
  const browser = await chromium.launch();

  const result = { url, generated: new Date().toISOString(), checks: {} };
  const consoleErrors = [];
  const consoleWarnings = [];
  const pageErrors = [];
  const requests = [];

  const ctx = await browser.newContext({ viewport: { width: 1440, height: 900 } });
  const page = await ctx.newPage();
  page.on("console", (m) => {
    if (m.type() === "error") consoleErrors.push(m.text());
    if (m.type() === "warning") consoleWarnings.push(m.text());
  });
  page.on("pageerror", (e) => pageErrors.push(String(e)));
  page.on("request", (r) => requests.push(r.url()));

  await page.goto(url, { waitUntil: "load" });
  await page.waitForTimeout(500);

  const title = await page.title();
  const h1 = (await page.locator("h1").innerText()).trim();
  result.checks.title = title;
  result.checks.h1 = h1;

  const imgs = await page.evaluate(() =>
    Array.from(document.images).map((i) => ({
      src: i.getAttribute("src"),
      complete: i.complete,
      nw: i.naturalWidth,
      nh: i.naturalHeight,
    }))
  );
  result.checks.images = imgs;
  result.checks.imagesAllLoaded = imgs.every((i) => i.complete && i.nw > 0 && i.nh > 0);

  const overflow1440 = await page.evaluate(() => ({
    sw: document.documentElement.scrollWidth,
    iw: window.innerWidth,
    ok: document.documentElement.scrollWidth <= window.innerWidth,
  }));
  result.checks.overflow_1440 = overflow1440;

  // 交互：v1 切换
  await page.click("#btn-v1");
  await page.waitForTimeout(300);
  const s1 = await page.evaluate(() => ({
    state: window.__trialState,
    renderSrc: document.getElementById("img-render").getAttribute("src"),
    layerSrc: document.getElementById("img-layer").getAttribute("src"),
    verdict: document.getElementById("verdict").innerText,
    pressedV1: document.getElementById("btn-v1").getAttribute("aria-pressed"),
    pressedV2: document.getElementById("btn-v2").getAttribute("aria-pressed"),
  }));
  result.checks.toggleV1 = s1;
  await page.locator("#compare").screenshot({ path: path.join(shots, "compare_v1.png") });
  await page.screenshot({ path: path.join(shots, "compare_v1_1440.png"), fullPage: false });

  // 交互：v2 切换 + 叠加滑块
  await page.click("#btn-v2");
  await page.waitForTimeout(300);
  await page.evaluate(() => {
    const b = document.getElementById("blend");
    b.value = "35";
    b.dispatchEvent(new Event("input", { bubbles: true }));
  });
  await page.waitForTimeout(200);
  const s2 = await page.evaluate(() => ({
    state: window.__trialState,
    renderSrc: document.getElementById("img-render").getAttribute("src"),
    layerOpacity: document.getElementById("img-layer").style.opacity,
    verdict: document.getElementById("verdict").innerText,
    pressedV2: document.getElementById("btn-v2").getAttribute("aria-pressed"),
  }));
  result.checks.toggleV2AndBlend = s2;
  await page.locator("#compare").screenshot({ path: path.join(shots, "compare_v2.png") });
  await page.screenshot({ path: path.join(shots, "compare_overlay_1440.png"), fullPage: false });
  await page.screenshot({ path: path.join(shots, "compare_v2_1440.png"), fullPage: true });

  result.checks.consoleErrors = consoleErrors.length;
  result.checks.consoleWarnings = consoleWarnings.length;
  result.checks.pageErrors = pageErrors.length;
  result.checks.externalRequests = requests.filter((u) => !u.startsWith("file://")).length;
  result.checks.requestCount = requests.length;
  result.checks.consoleErrorSamples = consoleErrors.slice(0, 5);
  await ctx.close();

  // 移动端 390
  const ctx2 = await browser.newContext({ viewport: { width: 390, height: 844 } });
  const page2 = await ctx2.newPage();
  const ext2 = [];
  page2.on("request", (r) => { if (!r.url().startsWith("file://")) ext2.push(r.url()); });
  page2.on("pageerror", (e) => pageErrors.push(String(e)));
  await page2.goto(url, { waitUntil: "load" });
  await page2.waitForTimeout(400);
  const overflow390 = await page2.evaluate(() => ({
    sw: document.documentElement.scrollWidth,
    iw: window.innerWidth,
    ok: document.documentElement.scrollWidth <= window.innerWidth,
  }));
  result.checks.overflow_390 = overflow390;
  result.checks.externalRequests += ext2.length;
  await page2.screenshot({ path: path.join(shots, "compare_mobile_390.png"), fullPage: true });
  await ctx2.close();

  await browser.close();

  result.pass =
    result.checks.imagesAllLoaded &&
    overflow1440.ok &&
    overflow390.ok &&
    result.checks.toggleV1.renderSrc.includes("v1_1280x720.png") &&
    result.checks.toggleV2AndBlend.renderSrc.includes("v2_1280x720.png") &&
    result.checks.toggleV2AndBlend.layerOpacity === "0.35" &&
    result.checks.consoleErrors === 0 &&
    result.checks.pageErrors === 0 &&
    result.checks.externalRequests === 0;

  fs.writeFileSync(path.join(shots, "compare-verification.json"), JSON.stringify(result, null, 2) + "\n");
  console.log(JSON.stringify(result.checks, null, 1));
  console.log("COMPARE_VERIFY_OK=" + result.pass);
  process.exit(result.pass ? 0 : 1);
})().catch((e) => {
  console.error(e);
  process.exit(2);
});
