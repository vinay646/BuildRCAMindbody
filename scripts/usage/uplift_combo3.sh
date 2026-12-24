#!/usr/bin/env bash
# CHANGES QA (one test line, renewal quote 00001115 MB-ACC): line uplift 2 vs 5 vs 0, waiting for each reprice
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
L=$(q "SELECT Id FROM QuoteLineItem WHERE Quote.QuoteNumber='00001115' AND Product2.ProductCode='MB-ACC'" | jq -r '.[0].Id'); Q=$(q "SELECT Id FROM Quote WHERE QuoteNumber='00001115'" | jq -r '.[0].Id')
try() { sf data update record --sobject QuoteLineItem --record-id $L --values "UnitPriceUplift=$1" --target-org target --json >/dev/null 2>&1
  R=$(sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"graph\":{\"graphId\":\"rp\",\"records\":[{\"referenceId\":\"q1\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$Q\"}}}]}}" --target-org target 2>&1 | jq -c '.isSuccess')
  for i in 1 2 3 4 5 6; do sleep 10; S=$(q "SELECT CalculationStatus FROM Quote WHERE Id='$Q'" | jq -r '.[0].CalculationStatus'); [[ "$S" == Completed* ]] && break; done
  echo "UPLIFT=$1 ok=$R calc=$S $(q "SELECT NetUnitPrice, UnitPriceUplift, PriceRevisionPolicyId FROM QuoteLineItem WHERE Id='$L'")"; }
try 2; try 5; try 0; try 5
