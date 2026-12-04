#!/usr/bin/env bash
# CHANGES QA test data only for the GBP check: reprices one draft GBP quote line (same quantity) so it picks up the USD x rate price; then screenshots
set -uo pipefail
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
G=$(q "SELECT Id, QuoteId, Quote.QuoteNumber, Quote.MB_FX_Rate__c, Product2.Name, UnitPrice, NetUnitPrice, Quantity FROM QuoteLineItem WHERE Quote.CurrencyIsoCode = 'GBP' AND Quote.Status = 'Draft' AND Product2.ProductCode IN ('MB-ACC','MB-ULT','MB-STR') ORDER BY LastModifiedDate DESC LIMIT 1" | jq -c '.[0]')
echo "GBP before $G"; GQ=$(echo "$G" | jq -r .QuoteId); GL=$(echo "$G" | jq -r .Id)
B=$(jq -nc --arg q "$GQ" --arg l "$GL" --argjson qty "$(echo "$G" | jq .Quantity)" '{pricingPref:"Force",catalogRatesPref:"Skip",configurationPref:{configurationMethod:"Skip"},taxPref:"Skip",graph:{graphId:"g",records:[{referenceId:"q",record:{attributes:{type:"Quote",method:"PATCH",id:$q},Description:"FX reprice"}},{referenceId:"l",record:{attributes:{type:"QuoteLineItem",method:"PATCH",id:$l},Quantity:$qty}}]}}')
echo "reprice $(sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "$B" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}')"; sleep 8
G2=$(q "SELECT Quote.QuoteNumber, Quote.MB_FX_Rate__c, Product2.Name, UnitPrice, NetUnitPrice FROM QuoteLineItem WHERE Id = '$GL'" | jq -c '.[0]'); echo "GBP after $G2"
NET=$(echo "$G2" | jq -r '.NetUnitPrice'); NETTXT=$(python3 -c "print('GBP {:,.2f}'.format($NET))"); echo "click text $NETTXT"
CT=$(q "SELECT Id, ContractNumber, Account.Name, StartDate, EndDate, ContractTerm FROM Contract WHERE AccountId = '001i800000C8Qw5AAF' ORDER BY CreatedDate DESC LIMIT 1"); echo "CONTRACT $CT"; CTID=$(echo "$CT" | jq -r '.[0].Id // empty')
BSG=$(q "SELECT Id FROM BillingScheduleGroup WHERE ReferenceEntityId IN (SELECT Id FROM Asset WHERE AccountId = '001i800000C8Qw5AAF')" | jq -r '[.[].Id] | map("'"+.+"'") | join(",")')
BS=$(q "SELECT Id, Name, Status, TotalAmount, BillingPeriodAmount, BillingFrequency FROM BillingSchedule WHERE BillingScheduleGroupId IN ($BSG) ORDER BY TotalAmount DESC LIMIT 1" 2>/dev/null); echo "BILLSCHED $BS"; BSID=$(echo "$BS" | jq -r '.[0].Id // empty')
jq -n --arg gq "$GQ" --arg net "$NETTXT" --arg ct "$CTID" --arg bs "$BSID" '[
 {name:"g1_gbp_breakdown", path:"/lightning/r/Quote/\($gq)/view", tab:"Quote Lines", click:$net, wait:16000},
 {name:"g2_gbp_quote", path:"/lightning/r/Quote/\($gq)/view", scroll:900},
 {name:"r3_ramp_year2", path:"/lightning/r/Quote/0Q0i800000044JZCAY/view", tab:"Quote Lines", scroll:400, mx:700, my:760, wait:16000},
 {name:"c2_contract_kingcounty", path:"/lightning/r/Contract/\($ct)/view"},
 {name:"b2_billing_schedule", path:"/lightning/r/BillingSchedule/\($bs)/view"}
] | map(select(.path | test("/r/[A-Za-z]+//") | not))' > shots.json
jq -c '.[] | [.name,.path,.click]' shots.json
FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url')
T=$(mktemp -d); (cd $T && npm init -y >/dev/null && npm i playwright@1.49.1 >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1); echo "playwright ready: $?"
cp scripts/shots/shoot.mjs shots.json $T/; (cd $T && FRONTDOOR="$FRONT" node shoot.mjs); rm -rf shots; mkdir -p shots; cp $T/shots/*.png shots/ 2>/dev/null; ls shots
