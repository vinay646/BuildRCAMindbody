#!/usr/bin/env bash
# Read-only: price breakdown (waterfall) of the Accelerate line on 00000556 and on USD quote 00000553
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
for n in 00000556; do
 X=$(q "SELECT Id, PriceWaterfallIdentifier, PricingSource FROM QuoteLineItem WHERE Quote.QuoteNumber = '$n' AND Product2.ProductCode = 'MB-ACC' LIMIT 1"); echo "LINE $n $X"
 L=$(echo "$X" | jq -r '.[0].Id'); W=$(echo "$X" | jq -r '.[0].PriceWaterfallIdentifier')
 echo "WF $n $(sf api request rest "$API/connect/core-pricing/waterfall/$L/${W##*:}" --target-org target 2>&1 | jq -c '[.waterfall[] | {s: .sequence, n: .pricingElement.name, t: .pricingElement.elementType, in: (.inputParameters | del(.filterRules) | with_entries(select(.key|test("ListPrice|MbFx|formula|NetUnit|Subtotal|section")))), f: .inputParameters.filterRules, out: .outputParameters}]' 2>/dev/null | head -c 9000)"
done
