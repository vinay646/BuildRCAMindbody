#!/usr/bin/env bash
# Read-only + refresh: lookup tables used for volume discount, their source and sync time; full refresh of each, then add a GBP line
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
TODAY=$(date -u +%Y-%m-%d); END=$(date -u -d '+12 months -1 day' +%Y-%m-%d)
add() { Q=$1; E=$(q "SELECT PricebookEntryId, Product2Id FROM QuoteLineItem WHERE QuoteId = '$Q' ORDER BY CreatedDate LIMIT 1" | jq -c '.[0] | {Id: .PricebookEntryId, Product2Id}')
  B=$(jq -nc --arg id "$Q" --argjson e "$E" --arg s "$TODAY" --arg en "$END" '{pricingPref: "Force", catalogRatesPref: "Skip", configurationPref: {configurationMethod: "Skip"}, taxPref: "Skip",
  graph: {graphId: "d", records: [{referenceId: "q1", record: {attributes: {type: "Quote", method: "PATCH", id: $id}, Description: "diag"}},
    {referenceId: "l1", record: {attributes: {type: "QuoteLineItem", method: "POST"}, QuoteId: "@{q1.id}", Product2Id: $e.Product2Id, PricebookEntryId: $e.Id, Quantity: 1, StartDate: $s, EndDate: $en, PeriodBoundary: "Anniversary", BillingFrequency: "Monthly"}}]}}')
  sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "$B" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'; }
for n in 00000414 00000415 00000412 00000408; do echo "$n $(q "SELECT CurrencyIsoCode, CreatedDate, Account.Name, MB_FX_Rate__c FROM Quote WHERE QuoteNumber = '$n'" | jq -c '.[0] | [.CurrencyIsoCode, .CreatedDate, .Account.Name, .MB_FX_Rate__c]'): $(add $(q "SELECT Id FROM Quote WHERE QuoteNumber = '$n'" | jq -r '.[0].Id'))"; done
for n in $(q "SELECT QuoteNumber FROM Quote WHERE Name LIKE 'FX Test%' AND CreatedDate > 2026-12-03T17:30:00Z ORDER BY CreatedDate DESC LIMIT 2" | jq -r '.[].QuoteNumber'); do echo "$n $(q "SELECT CurrencyIsoCode, Account.Name, MB_FX_Rate__c, Opportunity.Pricebook2.Name FROM Quote WHERE QuoteNumber = '$n'" | jq -c '.[0] | [.CurrencyIsoCode, .Account.Name, .MB_FX_Rate__c]'): $(add $(q "SELECT Id FROM Quote WHERE QuoteNumber = '$n'" | jq -r '.[0].Id'))"; done
echo "PBE GBP ULT entries: $(q "SELECT Pricebook2.Name, ProductSellingModel.Name, UnitPrice, IsActive, MB_USD_List_Price__c FROM PricebookEntry WHERE CurrencyIsoCode = 'GBP' AND Product2.ProductCode = 'MB-ULT'" | jq -c '[.[] | [.Pricebook2.Name, .ProductSellingModel.Name, .UnitPrice, .IsActive, .MB_USD_List_Price__c]]')"
