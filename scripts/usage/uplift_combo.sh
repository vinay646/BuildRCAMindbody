#!/usr/bin/env bash
# CHANGES QA (one test line on renewal quote 00001115): which combination gives a single 5% uplift
API="/services/data/v$ORG_API"; P=1VCi800000004WfGAI
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
L=$(q "SELECT Id, QuoteId FROM QuoteLineItem WHERE Quote.QuoteNumber='00001115' AND Product2.ProductCode='MB-ACC'" | jq -r '.[0].Id'); Q=$(q "SELECT Id FROM Quote WHERE QuoteNumber='00001115'" | jq -r '.[0].Id')
try() { sf data update record --sobject QuoteLineItem --record-id $L --values "$1" --target-org target --json >/dev/null 2>&1
  sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"graph\":{\"graphId\":\"rp\",\"records\":[{\"referenceId\":\"q1\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$Q\"}}}]}}" --target-org target >/dev/null 2>&1; sleep 5
  echo "COMBO [$1] $(q "SELECT UnitPrice, NetUnitPrice, UnitPriceUplift, PriceRevisionPolicyId FROM QuoteLineItem WHERE Id='$L'")"; }
try "PriceRevisionPolicyId=$P UnitPriceUplift=0"
try "PriceRevisionPolicyId=$P UnitPriceUplift=5"
