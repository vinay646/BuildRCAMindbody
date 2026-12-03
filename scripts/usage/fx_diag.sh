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
echo "A with FX steps + recipe mapping: $(add)"
DT=$(q "SELECT Id FROM DecisionTable WHERE DeveloperName = 'MB_PBE_FX'" | jq -r '.[0].Id')
M=$(q "SELECT Id FROM PricingRecipeTableMapping WHERE LookupTableId = '$DT'" | jq -r '.[0].Id')
echo "recipe mappings: $(q "SELECT LookupTable.DeveloperName FROM PricingRecipeTableMapping WHERE PricingComponentType = 'ListPrice'" | jq -c '[.[].LookupTable.DeveloperName]')"
sf data delete record -s PricingRecipeTableMapping -i $M --target-org target --json | jq -c '{deleted: .status, message}'
sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1; sleep 20
echo "B without MB_PBE_FX recipe mapping: $(add)"
M2=$(q "SELECT Id FROM PricingRecipeTableMapping WHERE LookupTable.DeveloperName = 'MB_USD_Price_Book_Entries'" | jq -r '.[0].Id // empty')
[ -n "$M2" ] && { sf data delete record -s PricingRecipeTableMapping -i $M2 --target-org target --json | jq -c '{deleted_old_usd_table_mapping: .status}'; sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1; sleep 20; echo "B2 without old USD table mapping too: $(add)"; }
RC=$(q "SELECT Id FROM PricingRecipe WHERE IsActive = true" | jq -r '.[0].Id')
sf data create record -s PricingRecipeTableMapping -v "PricingRecipeId=$RC LookupTableId=$DT PricingComponentType=ListPrice" --target-org target --json | jq -c '{readded: .status}'
sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1; sleep 20
echo "C MB_PBE_FX mapping re-added (old USD table mapping gone): $(add)"
