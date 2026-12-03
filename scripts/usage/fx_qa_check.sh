#!/usr/bin/env bash
# Read-only + reprice: FX state in the org; entries that would convert (local 0, USD > 0); reprice recent quotes of each currency
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
echo "FX steps live: $(sf data query --use-tooling-api -q "SELECT Id FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' AND IsActive = true" --target-org target --json >/dev/null 2>&1; echo '-')"
echo "would convert (local 0, USD > 0): $(q "SELECT Pricebook2.Name b, Product2.ProductCode p, ProductSellingModel.Name m, CurrencyIsoCode c, MB_USD_List_Price__c u FROM PricebookEntry WHERE CurrencyIsoCode != 'USD' AND IsActive = true AND UnitPrice = 0 AND MB_USD_List_Price__c > 0" | jq -c '[.[] | "\(.b) \(.p) \(.m) \(.c) usd \(.u)"]')"
for c in USD GBP EUR AUD; do for Q in $(q "SELECT Id FROM Quote WHERE CurrencyIsoCode = '$c' AND Status = 'Draft' AND LineItemCount > 0 ORDER BY LastModifiedDate DESC LIMIT 2" | jq -r '.[].Id'); do
  before=$(q "SELECT TotalPrice FROM Quote WHERE Id = '$Q'" | jq -r '.[0].TotalPrice')
  r=$(sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"catalogRatesPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"d\",\"records\":[{\"referenceId\":\"q\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$Q\"},\"Description\":null}}]}}" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'); sleep 5
  echo "$c $(q "SELECT QuoteNumber, MB_FX_Rate__c, TotalPrice FROM Quote WHERE Id = '$Q'" | jq -c '.[0]') before $before reprice $r"; done; done
