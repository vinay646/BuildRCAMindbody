#!/usr/bin/env bash
# CHANGES the org: sets UnitPrice = 0 on all non-USD price book entries (every price book except Mindbody Floor Prices)
# that have a USD List Price, refreshes the price book lookup tables and re-syncs pricing.
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
W="CurrencyIsoCode != 'USD' AND Pricebook2.Name != 'Mindbody Floor Prices'"
echo "no USD List Price (left unchanged): $(q "SELECT Pricebook2.Name b, Product2.ProductCode p, CurrencyIsoCode c FROM PricebookEntry WHERE $W AND MB_USD_List_Price__c = null" | jq -c '[.[] | "\(.b) \(.p) \(.c)"]')"
q "SELECT Id FROM PricebookEntry WHERE $W AND MB_USD_List_Price__c != null AND UnitPrice != 0" | jq -r '"Id,UnitPrice", (.[] | "\(.Id),0")' > zero.csv
echo "entries to zero: $(($(wc -l < zero.csv)-1))"
[ "$(wc -l < zero.csv)" -gt 1 ] && sf data update bulk --sobject PricebookEntry --file zero.csv --wait 15 --target-org target --json 2>&1 | jq -c '{status, message}'
echo "after: $(q "SELECT Pricebook2.Name b, CurrencyIsoCode c, COUNT(Id) n, MAX(UnitPrice) mx FROM PricebookEntry WHERE CurrencyIsoCode != 'USD' GROUP BY Pricebook2.Name, CurrencyIsoCode" | jq -c '[.[] | "\(.b) \(.c): \(.n) entries, max price \(.mx)"]')"
for t in Price_Book_Entry_Decision_Table_v2 MB_PBE_FX; do
  B0=$(q "SELECT LastSyncDate FROM DecisionTable WHERE DeveloperName = '$t'" | jq -r '.[0].LastSyncDate')
  sf api request rest "$API/actions/standard/refreshDecisionTable" --method POST --body "{\"inputs\":[{\"DecisionTableApiName\":\"$t\"}]}" --target-org target >/dev/null
  for k in $(seq 1 20); do sleep 15; L=$(q "SELECT LastSyncDate FROM DecisionTable WHERE DeveloperName = '$t'" | jq -r '.[0].LastSyncDate'); [ "$L" != "$B0" ] && break; done; echo "refreshed $t: $B0 -> $L"; done
echo "sync pricing: $(sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target 2>&1 | tr -d '\n ')"
