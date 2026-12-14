#!/usr/bin/env bash
# READ ONLY UI: open Add Locations on a Nike Corporate quote, print the first screen (does not finish)
Q=$(sf data query --query "SELECT Id, QuoteNumber FROM Quote WHERE AccountId IN ('001i800000C8Nv1AAF','001i800000DPZcbAAH') AND Status='Draft' ORDER BY CreatedDate DESC LIMIT 1" --target-org target --json | jq -r '.result.records[0].Id')
echo "QUOTE $Q"
FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url')
T=$(mktemp -d); (cd $T && npm init -y >/dev/null && npm i playwright@1.49.1 >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1)
cat > $T/ui.mjs <<'JS'
import { chromium } from 'playwright';
const front = process.env.FRONTDOOR; const base = new URL(front).origin;
const browser = await chromium.launch(); const page = await browser.newPage({ viewport: { width: 1600, height: 1000 } });
await page.goto(front, { waitUntil: 'domcontentloaded', timeout: 90000 }); await page.waitForTimeout(12000);
await page.goto(`${base}/lightning/r/Quote/${process.env.QID}/view`, { waitUntil: 'domcontentloaded' }); await page.waitForTimeout(18000);
await page.getByRole('button', { name: 'Add Locations', exact: true }).click(); await page.waitForTimeout(12000);
console.log('SCREEN1', (await page.locator('[role="dialog"]:visible').last().innerText()).replace(/\s+/g, ' ').slice(0, 1200));
await browser.close();
JS
(cd $T && FRONTDOOR="$FRONT" QID="$Q" node ui.mjs)
