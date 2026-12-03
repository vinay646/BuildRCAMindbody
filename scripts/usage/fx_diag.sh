#!/usr/bin/env bash
# CHANGES dev: deactivates unused FX test lookup tables, then MB_PBE_FX if needed, adding a GBP line after each
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
Q=$(q "SELECT Id FROM Quote WHERE Name = 'FX Test GBP' ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].Id')
E=$(q "SELECT Id, Product2Id FROM PricebookEntry WHERE CurrencyIsoCode = 'GBP' AND Product2.ProductCode = 'MB-ULT' AND ProductSellingModel.Name = 'Term Monthly' AND Pricebook2.Name = 'UK (GBP)'" | jq -c '.[0]')
add() { TODAY=$(date -u +%Y-%m-%d); END=$(date -u -d '+12 months -1 day' +%Y-%m-%d)
  B=$(jq -nc --arg id "$Q" --argjson e "$E" --arg s "$TODAY" --arg en "$END" '{pricingPref: "Force", catalogRatesPref: "Skip", configurationPref: {configurationMethod: "Skip"}, taxPref: "Skip",
    graph: {graphId: "d", records: [{referenceId: "q1", record: {attributes: {type: "Quote", method: "PATCH", id: $id}, Description: "diag"}},
      {referenceId: "l1", record: {attributes: {type: "QuoteLineItem", method: "POST"}, QuoteId: "@{q1.id}", Product2Id: $e.Product2Id, PricebookEntryId: $e.Id, Quantity: 1, StartDate: $s, EndDate: $en, PeriodBoundary: "Anniversary", BillingFrequency: "Monthly"}}]}}')
  sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "$B" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'; sleep 6
  q "SELECT UnitPrice, Quote.MB_FX_Rate__c FROM QuoteLineItem WHERE QuoteId = '$Q' ORDER BY CreatedDate DESC LIMIT 1" | jq -c '.[0] | {UnitPrice, rate: .Quote.MB_FX_Rate__c}'; }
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
echo "MB_PBE_FX -> Inactive: $(sf data update record -s DecisionTable -i $DT -v 'Status=Inactive' --target-org target --json | jq -c '{status, message}')"
sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1; sleep 20
echo "G no FX steps, MB_PBE_FX inactive: $(add)"
Q=$(q "SELECT Id FROM Quote WHERE CurrencyIsoCode = 'USD' AND Name = 'P02 Pricing Test' ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].Id'); E=$(q "SELECT Id, Product2Id FROM PricebookEntry WHERE CurrencyIsoCode = 'USD' AND Product2.ProductCode = 'MB-ULT' AND ProductSellingModel.Name = 'Term Monthly' AND Pricebook2.Name = 'North America & Asia (USD)'" | jq -c '.[0]')
echo "H same on a USD quote: $(add)"
