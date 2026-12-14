// READ ONLY recon: quote with line groups - list line editor buttons, group action menus, and per-line actions (no save, no menu item clicked)
import { chromium } from 'playwright';
import fs from 'fs';
const cfg = JSON.parse(fs.readFileSync('flow.json', 'utf8')); const front = process.env.FRONTDOOR; const base = new URL(front).origin;
fs.mkdirSync('shots', { recursive: true });
const browser = await chromium.launch(); const page = await browser.newPage({ viewport: { width: 1700, height: 1100 } });
const btns = async () => [...new Set((await page.getByRole('button').evaluateAll(els => els.filter(e => e.offsetParent).map(e => (e.getAttribute('aria-label') || e.innerText || e.title || '').replace(/\s+/g,' ').trim()))).filter(x => x && x.length < 60))];
const menu = async () => [...new Set((await page.getByRole('menuitem').evaluateAll(els => els.filter(e => e.offsetParent).map(e => (e.innerText || e.getAttribute('aria-label') || '').replace(/\s+/g,' ').trim()))).filter(Boolean))];
await page.goto(front, { waitUntil: 'domcontentloaded', timeout: 90000 }); await page.waitForTimeout(12000);
await page.goto(`${base}/lightning/r/Quote/${cfg.quote}/view`, { waitUntil: 'domcontentloaded' }); await page.waitForTimeout(20000);
try { await page.getByRole('tab', { name: 'Quote Lines' }).first().click({ timeout: 8000 }); await page.waitForTimeout(20000); console.log('TAB OK'); } catch (e) { console.log('TAB_ERR', String(e).slice(0, 200)); }
await page.screenshot({ path: 'shots/g1_quote.png', fullPage: true });
console.log('Q_BUTTONS', JSON.stringify(await btns()));
console.log('Q_TEXT', (await page.locator('body').innerText()).replace(/\n+/g, ' | ').slice(1800, 6000));
// try opening each group's action menu (buttons whose label mentions the group name or 'action')
for (const g of cfg.groups) {
  try {
    const row = page.getByText(g, { exact: true }).first(); await row.scrollIntoViewIfNeeded({ timeout: 5000 });
    const box = await row.boundingBox(); console.log('GROUP_FOUND', g, JSON.stringify(box));
    const cand = page.locator(`button[aria-label*="${g}"], button[title*="${g}"]`);
    console.log('GROUP_BTNS', g, JSON.stringify(await cand.evaluateAll(els => els.map(e => e.getAttribute('aria-label') || e.title))));
    if (await cand.count()) { await cand.first().click(); await page.waitForTimeout(2500); console.log('GROUP_MENU', g, JSON.stringify(await menu())); await page.screenshot({ path: `shots/g2_menu_${g.replace(/\W+/g,'_')}.png` }); await page.keyboard.press('Escape'); }
  } catch (e) { console.log('GROUP_ERR', g, String(e).slice(0, 200)); }
}
// generic: open every visible 'Show actions' / 'More actions' button near the line table, list items
const acts = page.locator('button:visible').filter({ hasText: /^$/ });
const labels = await page.getByRole('button').evaluateAll(els => els.filter(e => e.offsetParent).map((e, i) => [i, e.getAttribute('aria-label') || e.title || '']).filter(([i, l]) => /action|more|menu/i.test(l)));
console.log('ACTION_BTNS', JSON.stringify(labels.slice(0, 40)));
let n = 0;
for (const [i, l] of labels.slice(0, 8)) {
  try { await page.getByRole('button').nth(i).click({ timeout: 4000 }); await page.waitForTimeout(2000); console.log('MENU', i, l, JSON.stringify(await menu())); await page.screenshot({ path: `shots/g3_menu_${n++}.png` }); await page.keyboard.press('Escape'); await page.waitForTimeout(800); } catch (e) {}
}
// select first line checkbox to see bulk actions
try { const cb = page.getByRole('checkbox'); console.log('CHECKBOXES', await cb.count()); if (await cb.count() > 1) { await cb.nth(1).check({ timeout: 4000 }); await page.waitForTimeout(2000); console.log('AFTER_SELECT_BUTTONS', JSON.stringify(await btns())); await page.screenshot({ path: 'shots/g4_selected.png' }); } } catch (e) { console.log('CB_ERR', String(e).slice(0, 200)); }
await browser.close();
