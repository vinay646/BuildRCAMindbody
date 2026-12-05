// Read-only-ish recon: Quote › Browse Catalogs; lists the screen's buttons and texts (does not save)
import { chromium } from 'playwright';
import fs from 'fs';
const cfg = JSON.parse(fs.readFileSync('flow.json', 'utf8')); const front = process.env.FRONTDOOR; const base = new URL(front).origin;
fs.mkdirSync('shots', { recursive: true });
const browser = await chromium.launch(); const page = await browser.newPage({ viewport: { width: 1600, height: 1000 } });
const btns = async () => [...new Set((await page.getByRole('button').evaluateAll(els => els.filter(e => e.offsetParent).map(e => (e.getAttribute('aria-label') || e.innerText || e.title || '').replace(/\s+/g,' ').trim()))).filter(x => x && x.length < 50))];
await page.goto(front, { waitUntil: 'domcontentloaded', timeout: 90000 }); await page.waitForTimeout(12000);
await page.goto(`${base}/lightning/r/Quote/${cfg.quote}/view`, { waitUntil: 'domcontentloaded' }); await page.waitForTimeout(15000);
await page.getByRole('button', { name: 'Browse Catalogs', exact: true }).first().click(); await page.waitForTimeout(20000);
console.log('CAT_URL', page.url()); console.log('CAT_BUTTONS', JSON.stringify(await btns())); await page.screenshot({ path: 'shots/c1_catalog.png' });
const txt = (await page.locator('body').innerText()).replace(/\n+/g, ' | ').slice(0, 2500); console.log('CAT_TEXT', txt);
for (const t of ['Mindbody Products', 'Subscriptions', 'Plans']) { try { await page.getByText(t, { exact: true }).first().click({ timeout: 5000 }); await page.waitForTimeout(8000); console.log('CLICKED', t); console.log('CAT_BUTTONS2', JSON.stringify(await btns())); console.log('CAT_TEXT2', (await page.locator('body').innerText()).replace(/\n+/g, ' | ').slice(0, 2500)); await page.screenshot({ path: 'shots/c2_catalog.png' }); break; } catch (e) {} }
await browser.close();
