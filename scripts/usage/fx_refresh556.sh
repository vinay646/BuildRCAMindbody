#!/usr/bin/env bash
# CHANGES the org (cache only): refresh the two price lookup tables, then reprice quote 00000556
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
for t in Price_Book_Entry_Decision_Table_v2 MB_PBE_FX; do
  B0=$(q "SELECT LastSyncDate FROM DecisionTable WHERE DeveloperName = '$t'" | jq -r '.[0].LastSyncDate')
  r=$(sf api request rest "$API/actions/standard/refreshDecisionTable" --method POST --body "{\"inputs\":[{\"DecisionTableApiName\":\"$t\"}]}" --target-org target 2>&1 | jq -c '[.[]? | {isSuccess, errors}]')
  for i in $(seq 1 20); do sleep 15; L=$(q "SELECT LastSyncDate FROM DecisionTable WHERE DeveloperName = '$t'" | jq -r '.[0].LastSyncDate'); [ "$L" != "$B0" ] && break; done
  echo "REFRESH $t $r before $B0 after $L"
done
QID=0Q0i80000009jKTCAY
r=$(sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"catalogRatesPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"d\",\"records\":[{\"referenceId\":\"q\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$QID\"},\"Description\":null}}]}}" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse}'); sleep 10
echo "REPRICE $r -> $(q "SELECT Product2.ProductCode, ListPrice, UnitPrice FROM QuoteLineItem WHERE QuoteId = '$QID' AND ParentQuoteLineItemId = null") total $(q "SELECT GrandTotal FROM Quote WHERE Id = '$QID'")"
