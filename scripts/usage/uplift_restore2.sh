#!/usr/bin/env bash
# CHANGES QA: put Test Policy formula back to PolicyAdjustment; restore policy on open-quote lines; one confirm test
API="/services/data/v$ORG_API"; P=1VCi800000004WfGAI
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
reprice() { sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"graph\":{\"graphId\":\"rp\",\"records\":[{\"referenceId\":\"q1\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$1\"}}}]}}" --target-org target 2>&1 | jq -c '.isSuccess'
  for i in 1 2 3 4 5 6; do sleep 10; S=$(q "SELECT CalculationStatus FROM Quote WHERE Id='$1'" | jq -r '.[0].CalculationStatus'); [[ "$S" == Completed* ]] && break; done; }
L=$(q "SELECT Id FROM QuoteLineItem WHERE Quote.QuoteNumber='00001115' AND Product2.ProductCode='MB-ACC'" | jq -r '.[0].Id'); Q=0Q0i8000000GjkLCAS
# confirm: formula 5, line uplift 0
sf data update record --sobject QuoteLineItem --record-id $L --values "UnitPriceUplift=0" --target-org target >/dev/null 2>&1; reprice $Q >/dev/null
echo "CONFIRM formula=5 uplift=0 -> $(q "SELECT NetUnitPrice FROM QuoteLineItem WHERE Id='$L'")"
echo "POLICY BACK $(sf data update record --sobject PriceRevisionPolicy --record-id $P --values "Formula=PolicyAdjustment PolicyType=Flat" --target-org target --json | jq -c '.status') $(q "SELECT PolicyType, Formula, LastModifiedBy.Name FROM PriceRevisionPolicy WHERE Id='$P'")"
sf data update record --sobject QuoteLineItem --record-id $L --values "UnitPriceUplift=5" --target-org target >/dev/null 2>&1
QS="'0Q0i8000000GKVpCAO','0Q0i8000000GPVVCA4','0Q0i8000000GPs5CAG','0Q0i8000000Gh2bCAC','0Q0i8000000GjM9CAK','0Q0i8000000GjkLCAS','0Q0i8000000Go8vCAC'"
IDS=$(q "SELECT Id FROM QuoteLineItem WHERE QuoteId IN ($QS) AND PriceRevisionPolicyId = null" | jq -r '.[].Id')
n=0; for I in $IDS; do sf data update record --sobject QuoteLineItem --record-id $I --values "PriceRevisionPolicyId=$P" --target-org target >/dev/null 2>&1 && n=$((n+1)); done; echo "RESTORED $n"
for QID in $(echo $QS | tr -d "'" | tr ',' ' '); do reprice $QID >/dev/null; done
echo "WITH POLICY NOW $(q "SELECT COUNT(Id) n FROM QuoteLineItem WHERE QuoteId IN ($QS) AND PriceRevisionPolicyId != null") TOTAL $(q "SELECT COUNT(Id) n FROM QuoteLineItem WHERE QuoteId IN ($QS)")"
echo "PRICES $(q "SELECT Quote.QuoteNumber, Product2.ProductCode, NetUnitPrice, UnitPriceUplift FROM QuoteLineItem WHERE QuoteId IN ($QS) AND NetUnitPrice > 0")"
