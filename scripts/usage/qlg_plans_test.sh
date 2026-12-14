#!/usr/bin/env bash
# CHANGES QA: deploy Add Locations plan picker (Apex, LWC, flow), then test on a fresh test quote: Starter at Downtown, Ultimate at Uptown
./scripts/usage/qlg_deploy.sh
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1; }
R=001i800000DPZcbAAH; L1=001i800000DPUcxAAH; L2=001i800000DObOlAAL
PB=$(q "SELECT Id FROM Pricebook2 WHERE Name='North America & Asia (USD)'" | jq -r '.[0].Id')
CON=$(q "SELECT Id FROM Contact WHERE AccountId='$R' AND Billing_contact__c = true LIMIT 1" | jq -r '.[0].Id // empty')
OPP=$(sf data create record --sobject Opportunity --values "Name='Location Plans Test' AccountId=$R StageName=Prospecting CloseDate=$(date -u +%Y-%m-%d) Pricebook2Id=$PB CurrencyIsoCode=USD" --target-org target --json | jq -r '.result.id // .message'); echo "opp=$OPP"
QR=$(rest POST /sobjects/Quote "{\"Name\":\"Location Plans Test\",\"OpportunityId\":\"$OPP\",\"Pricebook2Id\":\"$PB\",\"BillToContactId\":\"$CON\",\"RLM_TermMonths__c\":12,\"Location_count__c\":2}"); QUOTE=$(echo "$QR" | jq -r '.id // empty' 2>/dev/null); echo "QUOTE $QUOTE $(echo $QR | head -c 300)"
[ -z "$QUOTE" ] && exit 0
sleep 5
for G in "1:$L1:Groups Test Downtown 12120545" "2:$L2:Groups Test Uptown 12120545"; do IFS=: read SO LA NM <<< "$G"
  S=$(q "SELECT Id FROM ContactPointAddress WHERE ParentId='$LA' AND AddressType IN ('Shipping','Both') LIMIT 1" | jq -r '.[0].Id // empty')
  echo "GROUP $(rest POST /sobjects/QuoteLineGroup "{\"QuoteId\":\"$QUOTE\",\"Name\":\"$NM\",\"SortOrder\":$SO,\"Location_Account__c\":\"$LA\",\"Ship_To_Address__c\":\"$S\"}" | tr -d '\n' | head -c 200)"
done
run() { sed -e "s/QUOTE_ID/$QUOTE/" -e "s/PLANS/'$L1:MB-STR', '$L2:MB-ULT'/" scripts/usage/apex/qlg_plans_run.apex > /tmp/run.apex; ./scripts/run-apex.sh /tmp/run.apex "qlg plans $1"; }
echo "== first run"; run 1
echo "LINES $(q "SELECT QuoteLineGroup.Name, Product2.ProductCode, NetUnitPrice, NetTotalPrice, SubscriptionTerm, BillingFrequency, Location_Account__r.Name FROM QuoteLineItem WHERE QuoteId='$QUOTE' ORDER BY QuoteLineGroup.SortOrder, Product2.ProductCode")"
echo "== second run (should skip both)"; run 2
echo "COUNT $(q "SELECT COUNT(Id) n FROM QuoteLineItem WHERE QuoteId='$QUOTE'")"
# UI: open Add Locations, see screen 1 and the plan screen (does not finish)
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
console.log('SCREEN1', (await dlg().innerText()).replace(/\s+/g, ' ').slice(0, 600));
const boxes = dlg().getByRole('checkbox'); console.log('BOXES', await boxes.count());
for (let i = 1; i < await boxes.count(); i++) { try { await boxes.nth(i).click({ force: true, timeout: 3000 }); } catch (e) {} }
await page.waitForTimeout(1500);
await dlg().getByRole('button', { name: 'Next' }).click(); await page.waitForTimeout(8000);
console.log('SCREEN2', (await dlg().innerText()).replace(/\s+/g, ' ').slice(0, 800));
console.log('COMBOS', await dlg().locator('lightning-combobox').count());
await browser.close();
JS
(cd $T && FRONTDOOR="$FRONT" QID="$QUOTE" node ui.mjs)
echo "IDS quote=$QUOTE opp=$OPP"
