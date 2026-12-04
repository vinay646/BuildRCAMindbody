#!/usr/bin/env bash
# Read-only + reprice 00000556: full place response, then the price breakdown (waterfall) of the Accelerate line
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
Q=0Q0i80000009jKTCAY
L=$(q "SELECT Id FROM QuoteLineItem WHERE QuoteId = '$Q' AND Product2.ProductCode = 'MB-ACC'" | jq -r '.[0].Id'); echo "LINE $L"
R=$(sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"catalogRatesPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"d\",\"records\":[{\"referenceId\":\"q\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$Q\"},\"Description\":null}}]}}" --target-org target 2>&1)
echo "PLACE $(echo "$R" | head -c 1500)"
echo "QF $(sf sobject describe --sobject Quote --target-org target --json | jq -c '[.result.fields[] | select(.name|test("(?i)execution|pricing|calculat")) | .name]')"
echo "QLF $(sf sobject describe --sobject QuoteLineItem --target-org target --json | jq -c '[.result.fields[] | select(.name|test("(?i)execution|pricing|calculat|waterfall")) | .name]')"
sleep 8
EX=$(q "SELECT Id, PricingExecutionId FROM Quote WHERE Id = '$Q'" 2>/dev/null | jq -r '.[0].PricingExecutionId // empty')
echo "EXEC $EX"
for e in $EX $(echo "$R" | jq -r '.. | .executionId? // empty' 2>/dev/null | head -2); do
  echo "WF $e $(sf api request rest "$API/connect/core-pricing/waterfall/$L/$e" --target-org target 2>&1 | head -c 4000)"
done
echo "LOGS $(q "SELECT Id, Name, CreatedDate FROM SalesTransactionPricingLog LIMIT 1" 2>/dev/null | head -c 300)"
