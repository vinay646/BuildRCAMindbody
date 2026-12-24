#!/usr/bin/env bash
# CHANGES QA: create policy "MB Renewal Uplift" (Flat, formula 0) and test it on one renewal line (00001115 MB-ACC)
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
P=$(q "SELECT Id FROM PriceRevisionPolicy WHERE Name='MB Renewal Uplift'" | jq -r '.[0].Id // empty')
[ -z "$P" ] && P=$(sf data create record --sobject PriceRevisionPolicy --values "Name='MB Renewal Uplift' PolicyType=Flat Formula=0 EffectiveFrom=2026-01-01 EffectiveTo=2125-12-31 Region=US" --target-org target --json | jq -r '.result.id // .message')
echo "POLICY $P"
L=$(q "SELECT Id FROM QuoteLineItem WHERE Quote.QuoteNumber='00001115' AND Product2.ProductCode='MB-ACC'" | jq -r '.[0].Id'); Q=$(q "SELECT Id FROM Quote WHERE QuoteNumber='00001115'" | jq -r '.[0].Id')
try() { echo "UPD $(sf data update record --sobject QuoteLineItem --record-id $L --values "$1" --target-org target --json 2>&1 | jq -c '.status')"
  sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"graph\":{\"graphId\":\"rp\",\"records\":[{\"referenceId\":\"q1\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$Q\"}}}]}}" --target-org target >/dev/null 2>&1; sleep 5
  echo "COMBO [$1] $(q "SELECT NetUnitPrice, UnitPriceUplift, PriceRevisionPolicyId FROM QuoteLineItem WHERE Id='$L'")"; }
try "PriceRevisionPolicyId=$P UnitPriceUplift=5"
try "PriceRevisionPolicyId=$P UnitPriceUplift=0"
try "PriceRevisionPolicyId=$P UnitPriceUplift=5"
