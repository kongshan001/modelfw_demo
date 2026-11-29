// Headless runtime probe: console must be clean, GLB must yield a mesh, frames must draw.
// Run from this directory: node smoke.mjs
import { chromium } from '../../../product-scout/node_modules/playwright/index.mjs';

const browser = await chromium.launch({ headless: true });
const page = await browser.newPage({ viewport: { width: 960, height: 540 } });
const errors = [];
page.on('pageerror', (error) => errors.push(error.message));
page.on('console', (message) => {
  if (message.type() === 'error') errors.push(message.text());
});

await page.goto(process.argv[2] || 'http://127.0.0.1:8765/', { waitUntil: 'networkidle' });
await page.waitForFunction(
  () => window.__probeReady === true || window.__probeError !== null,
  null,
  { timeout: 20000 }
);
// Wait until the cube has actually been drawn (ground alone is 64 triangles).
await page.waitForFunction(
  () => (window.renderer?.info.render.triangles ?? 0) > 64,
  null,
  { timeout: 10000 }
);
const state = await page.evaluate(() => ({
  ready: window.__probeReady,
  error: window.__probeError,
  meshes: window.__probeMeshes,
  clips: window.__probeClips,
  drawCalls: window.renderer?.info.render.calls ?? 0,
  triangles: window.renderer?.info.render.triangles ?? 0,
  canvas: [window.renderer?.domElement.width ?? 0, window.renderer?.domElement.height ?? 0],
  threeRevision: window.__THREE__ ?? null,
}));
await page.screenshot({ path: 'docs/smoke-threejs.png' });
await browser.close();
console.log(JSON.stringify({ ...state, errors }, null, 2));
process.exit(errors.length || !state.ready || state.meshes < 1 || state.drawCalls < 1 ? 1 : 0);
