// CREATES QA test data via the UI: Quote › Browse Catalogs › Subscriptions › Accelerate (qty N) › Add › Add Selection to Quote
import { chromium } from 'playwright';
import fs from 'fs';
const cfg = JSON.parse(fs.readFileSync('flow.json', 'utf8')); const front = process.env.FRONTDOOR; const base = new URL(front).origin;
fs.mkdirSync('shots', { recursive: true });
const browser = await chromium.launch(); const page = await browser.newPage({ viewport: { width: 1600, height: 1000 } });
const shot = n => page.screenshot({ path: `shots/${n}.png` });
const dlg = () => page.locator('[role="dialog"], .slds-modal').last();
await page.goto(front, { waitUntil: 'domcontentloaded', timeout: 90000 }); await page.waitForTimeout(12000);
await page.goto(`${base}/lightning/r/Quote/${cfg.quote}/view`, { waitUntil: 'domcontentloaded' }); await page.waitForTimeout(15000);
await page.getByRole('button', { name: 'Browse Catalogs', exact: true }).first().click(); await page.waitForTimeout(20000);
try { await page.getByRole('button', { name: 'Subscriptions', exact: true }).first().click({ timeout: 8000 }); await page.waitForTimeout(8000); } catch (e) { console.log('NO_SUBS'); }
const rows = page.getByRole('row').filter({ hasText: new RegExp(`^\\s*${cfg.product}\\b`) });
let row = rows.first(); if (!(await row.count())) row = page.getByRole('row').filter({ hasText: cfg.product }).first();
console.log('ROW', (await row.innerText().catch(() => 'none')).replace(/\s+/g, ' ').slice(0, 300));
for (let i = 1; i < cfg.qty; i++) { try { await row.getByRole('button', { name: 'Increase Quantity' }).click({ timeout: 5000 }); await page.waitForTimeout(700); } catch (e) { console.log('NO_INC', String(e).slice(0, 100)); break; } }
await shot('a1_row'); 
try { await row.getByRole('button', { name: 'Add', exact: true }).click({ timeout: 8000 }); await page.waitForTimeout(6000); console.log('ADDED'); } catch (e) { console.log('NO_ADD', String(e).slice(0, 150)); }
await shot('a2_after_add');
try { await page.getByRole('button', { name: 'Add Selection to Quote' }).first().click({ timeout: 8000 }); await page.waitForTimeout(20000); console.log('ADD_SELECTION'); } catch (e) { console.log('NO_ADDSEL', String(e).slice(0, 150)); }
await shot('a3_after_add_selection');
const t = (await page.locator('body').innerText()).replace(/\n+/g, ' | '); const m = t.match(/(error|Error|couldn|can't|cannot)[^|]{0,200}/g); console.log('MSGS', JSON.stringify((m || []).slice(0, 6)));
console.log('URL', page.url());
await browser.close();
