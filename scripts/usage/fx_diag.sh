#!/usr/bin/env bash
# Read-only-ish: USD lookup table rows / status; reprice FX GBP quote and show line pricing fields
API="/services/data/v$ORG_API"
sf data query -q "SELECT DeveloperName, Status, LastSyncDate FROM DecisionTable WHERE DeveloperName = 'MB_USD_Price_Book_Entries'" --target-org target 2>&1 | tail -3
DT=$(sf data query -q "SELECT Id FROM DecisionTable WHERE DeveloperName = 'MB_USD_Price_Book_Entries'" --target-org target --json | jq -r '.result.records[0].Id')
P=$(sf data query -q "SELECT Product2Id, ProductSellingModelId FROM PricebookEntry WHERE Product2.ProductCode = 'MB-ULT' AND Pricebook2.Name = 'North America & Asia (USD)' AND ProductSellingModel.Name = 'Term Monthly'" --target-org target --json | jq -c '.result.records[0]')
B=$(sf data query -q "SELECT Id FROM Pricebook2 WHERE Name = 'North America & Asia (USD)'" --target-org target --json | jq -r '.result.records[0].Id')
body=$(jq -nc --argjson p "$P" --arg b "$B" '{conditions: [{fieldName: "Product2Id", value: $p.Product2Id}, {fieldName: "Pricebook2Id", value: $b}, {fieldName: "ProductSellingModelId", value: $p.ProductSellingModelId}]}')
echo "DT LOOKUP: $(sf api request rest "$API/connect/business-rules/decision-table/$DT" --method POST --body "$body" --target-org target 2>&1 | tr -d '\n' | head -c 600)"
echo "STD DT LOOKUP: $(sf api request rest "$API/connect/business-rules/decision-table/0lDhm00000017XREAY" --method POST --body "$(echo $body | jq -c '.conditions += [{fieldName: "CurrencyIsoCode", value: "USD"}]')" --target-org target 2>&1 | tr -d '\n' | head -c 400)"
Q=$(sf data query -q "SELECT Id FROM Quote WHERE Name = 'FX Test GBP' ORDER BY CreatedDate DESC LIMIT 1" --target-org target --json | jq -r '.result.records[0].Id')
sf data query -q "SELECT ListPrice, UnitPrice, NetUnitPrice, TotalPrice, PricebookEntry.UnitPrice, Discount FROM QuoteLineItem WHERE QuoteId = '$Q'" --target-org target 2>&1 | tail -3
sf data query -q "SELECT FIELDS(STANDARD) FROM QuoteLinePriceAdjustment WHERE QuoteLineItem.QuoteId = '$Q' LIMIT 10" --target-org target --json | jq -c '[.result.records[]? | {Name, AdjustmentSource, AdjustmentType, AdjustmentValue, AdjustmentAmountScope}]'
