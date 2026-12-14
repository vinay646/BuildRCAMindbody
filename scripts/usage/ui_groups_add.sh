#!/usr/bin/env bash
# CHANGES QA (test quote 00000843 only): console errors on Quote Lines + standard Add Group to see if its name shows
FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url')
T=$(mktemp -d); (cd $T && npm init -y >/dev/null && npm i playwright@1.49.1 >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1)
cat > $T/add.mjs <<'JS'
import { chromium } from 'playwright';
const front = process.env.FRONTDOOR; const base = new URL(front).origin; const q = process.env.QID;
const browser = await chromium.launch(); const page = await browser.newPage({ viewport: { width: 1700, height: 1100 } });
page.on('console', m => { if (['error','warning'].includes(m.type())) console.log('CONSOLE', m.type(), m.text().replace(/\s+/g,' ').slice(0, 400)); });
await page.goto(front, { waitUntil: 'domcontentloaded', timeout: 90000 }); await page.waitForTimeout(12000);
await page.goto(`${base}/lightning/r/Quote/${q}/view`, { waitUntil: 'domcontentloaded' }); await page.waitForTimeout(18000);
await page.getByRole('tab', { name: 'Quote Lines' }).first().click({ timeout: 8000 }); await page.waitForTimeout(18000);
const rows = async (tag) => console.log(tag, JSON.stringify(await page.locator('[role="row"]').evaluateAll(els => els.map(e => (e.innerText || '').replace(/\s+/g, ' ').trim().slice(0, 100)))));
await rows('BEFORE');
await page.getByRole('button', { name: 'Add Group', exact: true }).click(); await page.waitForTimeout(5000);
await rows('AFTER_ADD');
const inputs = await page.locator('input:visible').evaluateAll(els => els.map(e => [e.getAttribute('placeholder'), e.getAttribute('aria-label'), e.value, e.name]).slice(0, 15));
console.log('INPUTS', JSON.stringify(inputs));
console.log('DIALOGS', JSON.stringify(await page.locator('[role="dialog"]:visible').evaluateAll(els => els.map(e => e.innerText.replace(/\s+/g,' ').slice(0, 400)))));
try { await page.getByRole('button', { name: 'Save', exact: true }).last().click({ timeout: 5000 }); await page.waitForTimeout(15000); console.log('SAVED'); } catch (e) { console.log('SAVE_ERR', String(e).slice(0, 150)); }
await rows('AFTER_SAVE');
await page.reload({ waitUntil: 'domcontentloaded' }); await page.waitForTimeout(15000);
try { await page.getByRole('tab', { name: 'Quote Lines' }).first().click({ timeout: 8000 }); await page.waitForTimeout(18000); } catch (e) {}
await rows('AFTER_RELOAD');
await browser.close();
JS
Q=$(sf data query --query "SELECT Id FROM Quote WHERE QuoteNumber = '00000843'" --target-org target --json | jq -r '.result.records[0].Id')
(cd $T && FRONTDOOR="$FRONT" QID="$Q" node add.mjs)
echo "QLG NOW $(sf data query --query "SELECT Id, Name, Type, SortOrder, Description, CreatedDate FROM QuoteLineGroup WHERE QuoteId='$Q'" --target-org target --json | jq -c '[.result.records[] | del(.attributes)]')"
