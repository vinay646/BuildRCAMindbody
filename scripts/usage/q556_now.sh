#!/usr/bin/env bash
# Read-only: current price of quote 00000556 and recent changes to the pricing setup
echo "NOW $(date -u)"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
echo "Q $(q "SELECT QuoteNumber, GrandTotal, LastPricedDate, LastModifiedBy.Name FROM Quote WHERE QuoteNumber = '00000556'")"
echo "L $(q "SELECT Product2.ProductCode, ListPrice, UnitPrice, NetUnitPrice, LastModifiedDate, LastModifiedBy.Name FROM QuoteLineItem WHERE Quote.QuoteNumber = '00000556' ")"
echo "GBPQ $(q "SELECT QuoteNumber, GrandTotal, LastPricedDate FROM Quote WHERE CurrencyIsoCode = 'GBP' AND LastModifiedDate = LAST_N_DAYS:1 ORDER BY LastModifiedDate DESC LIMIT 5")"
echo "ESV $(q "SELECT VersionNumber, IsActive, LastModifiedDate, LastModifiedBy.Name FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' AND LastModifiedDate = LAST_N_DAYS:1")"
echo "DT $(q "SELECT DeveloperName, LastModifiedDate, LastModifiedBy.Name, LastSyncDate FROM DecisionTable WHERE LastModifiedDate = LAST_N_DAYS:1")"
