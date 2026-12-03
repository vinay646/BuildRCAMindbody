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
echo "tables: $(q "SELECT DeveloperName, Status, UsageType FROM DecisionTable WHERE SourceObject = 'PricebookEntry'" | jq -c '[.[] | "\(.DeveloperName) \(.Status) \(.UsageType)"]')"
for t in MB_USD_PBE MB_USD_Price_Book_Entries; do id=$(q "SELECT Id FROM DecisionTable WHERE DeveloperName = '$t'" | jq -r '.[0].Id // empty'); [ -n "$id" ] && echo "$t -> Inactive: $(sf data update record -s DecisionTable -i $id -v 'Status=Inactive' --target-org target --json | jq -c '{status, message}')"; done
sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1; sleep 20
echo "F after deactivating unused test tables: $(add)"
