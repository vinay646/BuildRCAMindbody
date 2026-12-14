#!/usr/bin/env bash
# READ ONLY UI: group rows text on quotes 00000843 (PST groups) and 00000844 (renamed via DML)
FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url')
T=$(mktemp -d); (cd $T && npm init -y >/dev/null && npm i playwright@1.49.1 >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1)
cat > $T/rows.mjs <<'JS'
import { chromium } from 'playwright';
const front = process.env.FRONTDOOR; const base = new URL(front).origin; const quotes = process.env.QIDS.split(',');
const browser = await chromium.launch(); const page = await browser.newPage({ viewport: { width: 1700, height: 1100 } });
await page.goto(front, { waitUntil: 'domcontentloaded', timeout: 90000 }); await page.waitForTimeout(12000);
for (const q of quotes) {
  await page.goto(`${base}/lightning/r/Quote/${q}/view`, { waitUntil: 'domcontentloaded' }); await page.waitForTimeout(18000);
  try { await page.getByRole('tab', { name: 'Quote Lines' }).first().click({ timeout: 8000 }); await page.waitForTimeout(18000); } catch (e) {}
  const rows = await page.locator('[role="row"]').evaluateAll(els => els.map(e => (e.innerText || '').replace(/\s+/g, ' ').trim().slice(0, 140)));
  console.log('UIROWS', q, JSON.stringify(rows.slice(0, 8)));
  const hdr = await page.locator('[role="row"]').nth(2).evaluate(e => e.outerHTML.replace(/\s+/g,' ').slice(0, 2500)).catch(() => '');
  console.log('UIHDR', q, hdr);
}
await browser.close();
JS
Q843=$(sf data query --query "SELECT Id FROM Quote WHERE QuoteNumber = '00000843'" --target-org target --json | jq -r '.result.records[0].Id')
Q841=$(sf data query --query "SELECT Id FROM Quote WHERE QuoteNumber = '00000841'" --target-org target --json | jq -r '.result.records[0].Id')
(cd $T && FRONTDOOR="$FRONT" QIDS="$Q843,$Q841" node rows.mjs)
