// Takes screenshots of Salesforce record pages. Input: shots.json [{name, path, wait}] and FRONTDOOR (login URL).
import { chromium } from 'playwright';
import fs from 'fs';
const list = JSON.parse(fs.readFileSync('shots.json', 'utf8'));
const front = process.env.FRONTDOOR;
const base = new URL(front).origin;
fs.mkdirSync('shots', { recursive: true });
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1600, height: 1000 }, deviceScaleFactor: 1 });
await page.goto(front, { waitUntil: 'domcontentloaded', timeout: 90000 });
await page.waitForTimeout(12000);
for (const s of list) {
  try {
    await page.goto(base + s.path, { waitUntil: 'domcontentloaded', timeout: 90000 });
    await page.waitForTimeout(s.wait || 14000);
    await page.screenshot({ path: `shots/${s.name}.png`, fullPage: false });
    console.log('SHOT', s.name, s.path);
  } catch (e) { console.log('FAIL', s.name, String(e).slice(0, 200)); }
}
await browser.close();
