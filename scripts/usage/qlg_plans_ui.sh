#!/usr/bin/env bash
# CHANGES QA (new test quote): full UI run of Add Locations - Downtown Accelerate, Uptown Starter - then check lines
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1; }
R=001i800000DPZcbAAH
PB=$(q "SELECT Id FROM Pricebook2 WHERE Name='North America & Asia (USD)'" | jq -r '.[0].Id')
CON=$(q "SELECT Id FROM Contact WHERE AccountId='$R' AND Billing_contact__c = true LIMIT 1" | jq -r '.[0].Id // empty')
OPP=$(sf data create record --sobject Opportunity --values "Name='Location Plans UI Test' AccountId=$R StageName=Prospecting CloseDate=$(date -u +%Y-%m-%d) Pricebook2Id=$PB CurrencyIsoCode=USD" --target-org target --json | jq -r '.result.id // .message')
QUOTE=$(rest POST /sobjects/Quote "{\"Name\":\"Location Plans UI Test\",\"OpportunityId\":\"$OPP\",\"Pricebook2Id\":\"$PB\",\"BillToContactId\":\"$CON\",\"RLM_TermMonths__c\":12,\"Location_count__c\":2}" | jq -r '.id // empty' 2>/dev/null); echo "QUOTE $QUOTE OPP $OPP"
[ -z "$QUOTE" ] && exit 0
FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url')
T=$(mktemp -d); (cd $T && npm init -y >/dev/null && npm i playwright@1.49.1 >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1)
cat > $T/ui.mjs <<'JS'
import { chromium } from 'playwright';
const front = process.env.FRONTDOOR; const base = new URL(front).origin;
const browser = await chromium.launch(); const page = await browser.newPage({ viewport: { width: 1600, height: 1000 } });
page.on('console', m => { if (m.type() === 'error') console.log('CONSOLE', m.text().slice(0, 300)); });
await page.goto(front, { waitUntil: 'domcontentloaded', timeout: 90000 }); await page.waitForTimeout(12000);
await page.goto(`${base}/lightning/r/Quote/${process.env.QID}/view`, { waitUntil: 'domcontentloaded' }); await page.waitForTimeout(18000);
await page.getByRole('button', { name: 'Add Locations', exact: true }).click(); await page.waitForTimeout(12000);
const dlg = () => page.locator('[role="dialog"]:visible').last();
const boxes = dlg().getByRole('checkbox');
for (let i = 1; i < await boxes.count(); i++) { try { await boxes.nth(i).click({ force: true, timeout: 3000 }); } catch (e) {} }
await page.waitForTimeout(1500);
await dlg().getByRole('button', { name: 'Next' }).click(); await page.waitForTimeout(8000);
const pick = async (idx, label) => { const c = dlg().locator('lightning-combobox').nth(idx); await c.locator('button, input').first().click(); await page.waitForTimeout(1200); await page.getByRole('option', { name: label, exact: true }).last().click(); await page.waitForTimeout(800); };
await pick(1, 'Accelerate'); await pick(2, 'Starter');
console.log('SCREEN2', (await dlg().innerText()).replace(/\s+/g, ' ').slice(0, 500));
await dlg().getByRole('button', { name: 'Next' }).click(); await page.waitForTimeout(30000);
console.log('DONE', (await dlg().innerText()).replace(/\s+/g, ' ').slice(0, 700));
await browser.close();
JS
(cd $T && FRONTDOOR="$FRONT" QID="$QUOTE" node ui.mjs)
sleep 5
echo "GROUPS $(q "SELECT Name, Location_Account__r.Name, Ship_To_Address__c FROM QuoteLineGroup WHERE QuoteId='$QUOTE' ORDER BY SortOrder")"
echo "PLANS $(q "SELECT QuoteLineGroup.Name, Product2.ProductCode, NetUnitPrice, Location_Account__r.Name FROM QuoteLineItem WHERE QuoteId='$QUOTE' AND Product2.ProductCode IN ('MB-STR','MB-ACC','MB-ULT','MB-ENT')")"
echo "COUNT $(q "SELECT COUNT(Id) n FROM QuoteLineItem WHERE QuoteId='$QUOTE'")"
