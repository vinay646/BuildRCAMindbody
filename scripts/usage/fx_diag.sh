#!/usr/bin/env bash
# CHANGES dev (diagnosis): add a GBP line A) with FX steps, B) after removing the MB_PBE_FX recipe mapping, C) after re-adding it
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
Q=$(q "SELECT Id FROM Quote WHERE Name = 'FX Test GBP' ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].Id')
E=$(q "SELECT Id, Product2Id FROM PricebookEntry WHERE CurrencyIsoCode = 'GBP' AND Product2.ProductCode = 'MB-ULT' AND ProductSellingModel.Name = 'Term Monthly' AND Pricebook2.Name = 'UK (GBP)'" | jq -c '.[0]')
add() { TODAY=$(date -u +%Y-%m-%d); END=$(date -u -d '+12 months -1 day' +%Y-%m-%d)
  B=$(jq -nc --arg id "$Q" --argjson e "$E" --arg s "$TODAY" --arg en "$END" '{pricingPref: "Force", catalogRatesPref: "Skip", configurationPref: {configurationMethod: "Skip"}, taxPref: "Skip",
    graph: {graphId: "d", records: [{referenceId: "q1", record: {attributes: {type: "Quote", method: "PATCH", id: $id}, Description: "diag"}},
      {referenceId: "l1", record: {attributes: {type: "QuoteLineItem", method: "POST"}, QuoteId: "@{q1.id}", Product2Id: $e.Product2Id, PricebookEntryId: $e.Id, Quantity: 1, StartDate: $s, EndDate: $en, PeriodBoundary: "Anniversary", BillingFrequency: "Monthly"}}]}}')
  sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "$B" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'; sleep 6
  q "SELECT UnitPrice, MB_FX_Dummy__c FROM QuoteLineItem WHERE QuoteId = '$Q' ORDER BY CreatedDate DESC LIMIT 1" >/dev/null; q "SELECT UnitPrice FROM QuoteLineItem WHERE QuoteId = '$Q' ORDER BY CreatedDate DESC LIMIT 1"; }
R=$PWD; DT=$(q "SELECT Id FROM DecisionTable WHERE DeveloperName = 'MB_PBE_FX'" | jq -r '.[0].Id')
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
pp() { rm -rf d; sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target --json >/dev/null 2>&1
  F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1); mkdir -p d/expressionSetDefinition
  FX_DT_ID=$DT python3 "$R/scripts/usage/py/$1" "$F" d/expressionSetDefinition/RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml || return 1
  VID=$(sf data query -q "SELECT Id FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' AND IsActive = true" --target-org target --json | jq -r '.result.records[0].Id')
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=false' --target-org target --json >/dev/null
  sf project deploy start --source-dir d --target-org target --wait 30 --json 2>&1 | jq -c '{status: .result.status}'
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=true' --target-org target --json >/dev/null
  sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1; sleep 15; }
pp fx_pp_revert.py
echo "D WITHOUT FX steps: $(add)"
Q2=$(q "SELECT Id FROM Quote WHERE CurrencyIsoCode = 'USD' AND Name = 'P02 Pricing Test' ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].Id')
echo "volume tiers by schedule/currency (dupes?): $(q "SELECT PriceAdjustmentSchedule.Name s, Product2Id p, CurrencyIsoCode c, LowerBound l, COUNT(Id) n FROM PriceAdjustmentTier GROUP BY PriceAdjustmentSchedule.Name, Product2Id, CurrencyIsoCode, LowerBound HAVING COUNT(Id) > 1" | jq -c '.[:5]')"
pp fx_pp_patch2.py; echo "E with FX steps again: $(add)"
