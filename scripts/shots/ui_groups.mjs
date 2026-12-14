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
// each 'Show Actions' (row/group menus): list items, no click on items
const sa = page.getByRole('button', { name: 'Show Actions' }); const cnt = await sa.count(); console.log('SHOW_ACTIONS', cnt);
for (const i of [0, 1, 2, cnt - 1]) {
  try { await sa.nth(i).scrollIntoViewIfNeeded(); await sa.nth(i).click({ timeout: 5000 }); await page.waitForTimeout(2500);
    const items = await page.locator('[role="menuitem"]:visible, lightning-menu-item:visible, [role="option"]:visible').evaluateAll(els => els.map(e => (e.innerText || e.getAttribute('aria-label') || '').replace(/\s+/g, ' ').trim()).filter(Boolean));
    console.log('ROW_MENU', i, JSON.stringify([...new Set(items)])); await page.keyboard.press('Escape'); await page.waitForTimeout(800);
  } catch (e) { console.log('ROW_MENU_ERR', i, String(e).slice(0, 150)); }
}
// group header rows: aria/name of rows that have no product
const rows = await page.locator('[role="row"]').evaluateAll(els => els.map(e => (e.innerText || '').replace(/\s+/g, ' ').trim().slice(0, 120)));
console.log('ROWS', JSON.stringify(rows.slice(0, 15)));
// Add Group dialog: open, list fields, cancel
try { await page.getByRole('button', { name: 'Add Group', exact: true }).click({ timeout: 5000 }); await page.waitForTimeout(3000);
  console.log('ADD_GROUP_DIALOG', (await page.locator('[role="dialog"]:visible, section:visible').last().innerText()).replace(/\s+/g, ' ').slice(0, 600));
  await page.keyboard.press('Escape'); } catch (e) { console.log('ADD_GROUP_ERR', String(e).slice(0, 150)); }
// select a line (force) to see bulk buttons
try { await page.getByRole('checkbox').nth(2).click({ force: true, timeout: 4000 }); await page.waitForTimeout(2000); console.log('AFTER_SELECT_BUTTONS', JSON.stringify((await btns()).filter(b => !/^(Sort by|Show .* Menu|Edit |Close )/.test(b)))); } catch (e) { console.log('CB_ERR', String(e).slice(0, 150)); }
await browser.close();
