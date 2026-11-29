import { chromium } from '../../../product-scout/node_modules/playwright/index.mjs';
import { fileURLToPath, pathToFileURL } from 'node:url';
import path from 'node:path';

const here = path.dirname(fileURLToPath(import.meta.url));
const out = path.resolve(here, '../../../docs/shots');
const pageUrl = pathToFileURL(path.join(here, 'router-overview.html')).href;

const browser = await chromium.launch({ headless: true });
const page = await browser.newPage({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 1 });
await page.goto(pageUrl, { waitUntil: 'load' });
await page.waitForTimeout(300);

const shots = [
  ['#hero', 'gamedev-skill-router-hero.png'],
  ['#active', 'gamedev-skill-router-active.png'],
  ['#blindtest', 'gamedev-skill-router-blindtest.png'],
];
for (const [selector, name] of shots) {
  await page.locator(selector).screenshot({ path: path.join(out, name) });
  console.log('wrote', path.join(out, name));
}
await browser.close();
