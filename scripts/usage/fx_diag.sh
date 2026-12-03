#!/usr/bin/env bash
# Read-only + refresh: lookup tables used for volume discount, their source and sync time; full refresh of each, then add a GBP line
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
q "SELECT PricingComponentType, LookupTable.DeveloperName, LookupTable.SourceObject, LookupTable.Status, LookupTable.LastSyncDate FROM PricingRecipeTableMapping" | jq -c '.[] | {t: .PricingComponentType, dt: .LookupTable.DeveloperName, src: .LookupTable.SourceObject, st: .LookupTable.Status, sync: .LookupTable.LastSyncDate}'
for t in $(q "SELECT LookupTable.DeveloperName FROM PricingRecipeTableMapping WHERE PricingComponentType IN ('VolumeDiscount','VolumeTierDiscount','ListPrice')" | jq -r '.[].LookupTable.DeveloperName'); do
  echo "refresh $t: $(sf api request rest "$API/actions/standard/refreshDecisionTable" --method POST --body "{\"inputs\":[{\"DecisionTableApiName\":\"$t\"}]}" --target-org target | jq -c '.[0] | {ok: .isSuccess, out: .outputValues, err: .errors}')"; done
sleep 240
q "SELECT DeveloperName, LastSyncDate FROM DecisionTable WHERE Status = 'Active'" | jq -c '[.[] | "\(.DeveloperName) \(.LastSyncDate)"]'
sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1; sleep 15
Q=$(q "SELECT Id FROM Quote WHERE Name = 'FX Test GBP' ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].Id')
E=$(q "SELECT Id, Product2Id FROM PricebookEntry WHERE CurrencyIsoCode = 'GBP' AND Product2.ProductCode = 'MB-ULT' AND ProductSellingModel.Name = 'Term Monthly' AND Pricebook2.Name = 'UK (GBP)'" | jq -c '.[0]')
TODAY=$(date -u +%Y-%m-%d); END=$(date -u -d '+12 months -1 day' +%Y-%m-%d)
B=$(jq -nc --arg id "$Q" --argjson e "$E" --arg s "$TODAY" --arg en "$END" '{pricingPref: "Force", catalogRatesPref: "Skip", configurationPref: {configurationMethod: "Skip"}, taxPref: "Skip",
  graph: {graphId: "d", records: [{referenceId: "q1", record: {attributes: {type: "Quote", method: "PATCH", id: $id}, Description: "diag"}},
    {referenceId: "l1", record: {attributes: {type: "QuoteLineItem", method: "POST"}, QuoteId: "@{q1.id}", Product2Id: $e.Product2Id, PricebookEntryId: $e.Id, Quantity: 1, StartDate: $s, EndDate: $en, PeriodBoundary: "Anniversary", BillingFrequency: "Monthly"}}]}}')
echo "J GBP add after refresh: $(sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "$B" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}')"
