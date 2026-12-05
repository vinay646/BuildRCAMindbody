// CREATES QA test records through the UI: Account › New Opportunity, Opportunity › New Quote. Prints form fields and results.
import { chromium } from 'playwright';
import fs from 'fs';
const cfg = JSON.parse(fs.readFileSync('flow.json', 'utf8')); const front = process.env.FRONTDOOR; const base = new URL(front).origin;
fs.mkdirSync('shots', { recursive: true });
const browser = await chromium.launch(); const page = await browser.newPage({ viewport: { width: 1600, height: 1000 } });
const shot = async n => page.screenshot({ path: `shots/${n}.png` });
const labels = async () => [...new Set(await page.locator('[role="dialog"] label, [role="dialog"] legend, [role="dialog"] .slds-form-element__label').evaluateAll(els => els.filter(e => e.offsetParent).map(e => e.innerText.replace(/\s+/g, ' ').trim()).filter(Boolean)))];
async function fillByLabel(lbl, val) {
  const box = page.locator('[role="dialog"]').getByLabel(lbl, { exact: false }).first();
  await box.click({ timeout: 6000 }); await box.fill(val); await page.waitForTimeout(500);
}
async function pickCombo(lbl, val) {
  const sel = page.locator('[role="dialog"] select').filter({ has: page.locator(`option:text-is("${val}")`) });
  if (await sel.count()) { await sel.first().selectOption({ label: val }); await page.waitForTimeout(500); return; }
  const c = page.locator('[role="dialog"]').getByLabel(lbl, { exact: false }).first(); await c.click({ timeout: 6000 }); await page.waitForTimeout(800);
  await page.getByRole('option', { name: val, exact: true }).first().click({ timeout: 6000 }); await page.waitForTimeout(500);
}
async function save() { await page.locator('[role="dialog"]').getByRole('button', { name: /^(Save|Create)$/ }).first().click({ timeout: 8000 }); await page.waitForTimeout(12000); }
const errs = async () => (await page.locator('[role="dialog"] .slds-has-error, [role="dialog"] .forceFormPageError, [role="dialog"] [role="alert"]').allInnerTexts()).map(x => x.replace(/\s+/g, ' ').trim()).filter(Boolean);
await page.goto(front, { waitUntil: 'domcontentloaded', timeout: 90000 }); await page.waitForTimeout(12000);
// 1. Account › New Opportunity
if (cfg.mode !== 'quote') {
await page.goto(`${base}/lightning/r/Account/${cfg.account}/view`, { waitUntil: 'domcontentloaded' }); await page.waitForTimeout(15000);
await page.getByRole('button', { name: 'New Opportunity', exact: true }).first().click(); await page.waitForTimeout(8000);
console.log('OPP_FORM', JSON.stringify(await labels())); await shot('f1_new_opp_form');
for (const [k, v] of Object.entries(cfg.opp.text || {})) { try { await fillByLabel(k, v); } catch (e) { console.log('NOFILL', k, String(e).slice(0, 120)); } }
for (const [k, v] of Object.entries(cfg.opp.pick || {})) { try { await pickCombo(k, v); } catch (e) { console.log('NOPICK', k, String(e).slice(0, 120)); } }
await shot('f2_new_opp_filled'); await save(); console.log('OPP_ERRORS', JSON.stringify(await errs())); await shot('f3_after_opp_save');
}
let url = page.url(); const oid = cfg.oppId;
if (cfg.mode === 'quote' && oid) {
  await page.goto(`${base}/lightning/r/Opportunity/${oid}/view`, { waitUntil: 'domcontentloaded' }); await page.waitForTimeout(15000);
  await page.getByRole('button', { name: 'New Quote', exact: true }).first().click(); await page.waitForTimeout(10000);
  console.log('QUOTE_FORM', JSON.stringify(await labels())); await shot('f4_new_quote_form');
  for (const [k, v] of Object.entries(cfg.quote.text || {})) { try { await fillByLabel(k, v); } catch (e) { console.log('NOFILL', k, String(e).slice(0, 120)); } }
  for (const [k, v] of Object.entries(cfg.quote.pick || {})) { try { await pickCombo(k, v); } catch (e) { console.log('NOPICK', k, String(e).slice(0, 120)); } }
  await shot('f5_new_quote_filled'); await save(); console.log('QUOTE_ERRORS', JSON.stringify(await errs())); await shot('f6_after_quote_save');
  url = page.url(); console.log('URL', url); console.log('QUOTE_ID', (url.match(/Quote\/(0Q0\w{12,15})/) || [])[1] || '');
}
await browser.close();
