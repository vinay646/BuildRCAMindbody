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
    if (s.scrollTo) { try { await page.getByText(s.scrollTo, { exact: true }).first().scrollIntoViewIfNeeded({ timeout: 8000 }); await page.waitForTimeout(2500); } catch (e) { console.log('NOSCROLL', s.name); } }
    if (s.tab) { try { await page.getByRole('tab', { name: s.tab }).first().click({ timeout: 8000 }); await page.waitForTimeout(8000); } catch (e) { console.log('NOTAB', s.name); } }
    if (s.scroll) { try { await page.mouse.move(s.mx || 500, s.my || 700); for (let k = 0; k < s.scroll; k += 400) { await page.mouse.wheel(0, 400); await page.waitForTimeout(300); } await page.waitForTimeout(2500); } catch (e) { console.log('NOSCROLLPX', s.name); } }
    if (s.click) { try { await page.getByText(s.click, { exact: true }).first().click({ timeout: 10000 }); await page.waitForTimeout(5000); } catch (e) { console.log('NOCLICK', s.name, s.click); } }
    await page.screenshot({ path: `shots/${s.name}.png`, fullPage: false });
    console.log('SHOT', s.name, s.path);
  } catch (e) { console.log('FAIL', s.name, String(e).slice(0, 200)); }
}
await browser.close();
