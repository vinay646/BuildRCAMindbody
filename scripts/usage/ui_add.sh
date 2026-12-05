#!/usr/bin/env bash
# CREATES QA test data via the UI: adds Accelerate x3 to QA LOC UI quote 00000628 through Browse Catalogs
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
Q=$(q "SELECT Id FROM Quote WHERE QuoteNumber = '00000628'" | jq -r '.[0].Id')
FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url')
T=$(mktemp -d); (cd $T && npm init -y >/dev/null && npm i playwright@1.49.1 >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1)
jq -n --arg q "$Q" '{quote:$q, product:"Accelerate", qty:3}' > $T/flow.json; cp scripts/shots/ui_add.mjs $T/; (cd $T && FRONTDOOR="$FRONT" node ui_add.mjs)
sleep 15; echo "RESULT lines $(q "SELECT Product2.ProductCode, Quantity, UnitPrice, NetUnitPrice, ParentQuoteLineItemId FROM QuoteLineItem WHERE QuoteId = '$Q' AND ParentQuoteLineItemId = null")"
echo "RESULT quote $(q "SELECT QuoteNumber, Location_count__c, GrandTotal, CalculationStatus FROM Quote WHERE Id = '$Q'")"
rm -rf shots; mkdir -p shots; cp $T/shots/*.png shots/ 2>/dev/null
