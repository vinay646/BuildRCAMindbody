// Lists the buttons/actions on Salesforce record pages (read-only). Input: pages.json [{name, path}], FRONTDOOR.
import { chromium } from 'playwright';
import fs from 'fs';
const list = JSON.parse(fs.readFileSync('pages.json', 'utf8')); const front = process.env.FRONTDOOR; const base = new URL(front).origin;
fs.mkdirSync('shots', { recursive: true });
const browser = await chromium.launch(); const page = await browser.newPage({ viewport: { width: 1600, height: 1000 } });
await page.goto(front, { waitUntil: 'domcontentloaded', timeout: 90000 }); await page.waitForTimeout(12000);
for (const s of list) {
  await page.goto(base + s.path, { waitUntil: 'domcontentloaded', timeout: 90000 }); await page.waitForTimeout(15000);
  const names = async () => [...new Set((await page.getByRole('button').evaluateAll(els => els.filter(e => e.offsetParent).map(e => (e.getAttribute('aria-label') || e.innerText || e.title || '').trim()))).filter(x => x && x.length < 60))];
  console.log('BUTTONS', s.name, JSON.stringify(await names()));
  for (const more of ['Show more actions', 'Show More']) {
    try { await page.getByRole('button', { name: more }).first().click({ timeout: 4000 }); await page.waitForTimeout(2000);
      const items = await page.getByRole('menuitem').evaluateAll(els => els.filter(e => e.offsetParent).map(e => e.innerText.trim()));
      console.log('MENU', s.name, more, JSON.stringify(items)); await page.keyboard.press('Escape'); await page.waitForTimeout(800); } catch (e) {}
  }
  const tabs = await page.getByRole('tab').evaluateAll(els => els.filter(e => e.offsetParent).map(e => e.innerText.trim())); console.log('TABS', s.name, JSON.stringify(tabs));
  await page.screenshot({ path: `shots/${s.name}.png` });
}
await browser.close();
