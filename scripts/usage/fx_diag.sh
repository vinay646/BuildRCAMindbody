#!/usr/bin/env bash
# CHANGES the org (diagnosis, ends with the real FX steps re-applied): new GBP quote per check, line list price under variant formulas
sf project deploy start --source-dir deploy/fx-quote/main/default/permissionsets --target-org target --wait 20 --json | jq -c "{permset: .result.status, e: [.result.details.componentFailures? | if type==\"array\" then .[] else . end | select(.!=null) | .problem]}"
R=$PWD; API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
DT=$(q "SELECT Id FROM DecisionTable WHERE DeveloperName = 'MB_PBE_FX'" | jq -r '.[0].Id')
E=$(q "SELECT Id, Product2Id, Pricebook2Id, ProductSellingModelId, UnitPrice, MB_USD_List_Price__c FROM PricebookEntry WHERE CurrencyIsoCode = 'GBP' AND IsActive = true AND Product2.ProductCode = 'MB-ULT' AND ProductSellingModel.Name = 'Term Monthly' AND Pricebook2.MB_FX_Source_Pricebook__c != null LIMIT 1" | jq -c '.[0]'); echo "entry $E"
ACC=$(q "SELECT AccountId FROM Quote WHERE CurrencyIsoCode = 'GBP' AND CalculationStatus IN ('CompletedWithPricing','CompletedWithTax') ORDER BY LastModifiedDate DESC LIMIT 1" | jq -r '.[0].AccountId')
TODAY=$(date -u +%Y-%m-%d); END=$(date -u -d '+12 months -1 day' +%Y-%m-%d)
chk() { OPP=$(sf data create record -s Opportunity -v "Name='FX Diag GBP' AccountId=$ACC StageName=Prospecting CloseDate=$TODAY Pricebook2Id=$(echo $E | jq -r .Pricebook2Id) CurrencyIsoCode=GBP" --target-org target --json | jq -r '.result.id // .message')
  QU=$(sf data create record -s Quote -v "Name='FX Diag GBP' OpportunityId=$OPP Pricebook2Id=$(echo $E | jq -r .Pricebook2Id) StartDate=$TODAY RLM_TermMonths__c=12" --target-org target --json | jq -r '.result.id // .message')
  B=$(jq -nc --arg id "$QU" --argjson e "$E" --arg s "$TODAY" --arg en "$END" '{pricingPref: "Force", catalogRatesPref: "Skip", configurationPref: {configurationMethod: "Skip"}, taxPref: "Skip",
    graph: {graphId: "d", records: [{referenceId: "q1", record: {attributes: {type: "Quote", method: "PATCH", id: $id}, Description: "diag"}},
      {referenceId: "l1", record: {attributes: {type: "QuoteLineItem", method: "POST"}, QuoteId: "@{q1.id}", Product2Id: $e.Product2Id, PricebookEntryId: $e.Id, ProductSellingModelId: $e.ProductSellingModelId, Quantity: 1, StartDate: $s, EndDate: $en, PeriodBoundary: "Anniversary", BillingFrequency: "Monthly"}}]}}')
  r=$(sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "$B" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'); sleep 8
  echo "$r $(q "SELECT Quote.MB_FX_Rate__c, UnitPrice FROM QuoteLineItem WHERE QuoteId = '$QU'" | jq -c '.[0] | {rate: .Quote.MB_FX_Rate__c, UnitPrice}')"; }
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
pp() { rm -rf d; sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target --json >/dev/null 2>&1
  F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1); mkdir -p d/expressionSetDefinition
  FX_DT_ID=$DT python3 "$R/scripts/usage/py/$1" "$F" d/expressionSetDefinition/RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml >/dev/null || return 1
  VID=$(sf data query -q "SELECT Id FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' AND IsActive = true" --target-org target --json | jq -r '.result.records[0].Id')
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=false' --target-org target --json >/dev/null
  sf project deploy start --source-dir d --target-org target --wait 30 --json 2>&1 | jq -c '{status: .result.status}'
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=true' --target-org target --json >/dev/null
  sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1; sleep 15; }
echo "real steps, local 429 (expect 429 kept): $(chk)"
sf data update record -s PricebookEntry -i $(echo $E | jq -r .Id) -v "UnitPrice=0" --target-org target --json | jq -c '{zeroed: .status}'
for t in Price_Book_Entry_Decision_Table_v2 MB_PBE_FX; do B0=$(q "SELECT LastSyncDate FROM DecisionTable WHERE DeveloperName = '$t'" | jq -r '.[0].LastSyncDate'); sf api request rest "$API/actions/standard/refreshDecisionTable" --method POST --body "{\"inputs\":[{\"DecisionTableApiName\":\"$t\"}]}" --target-org target >/dev/null; for k in $(seq 1 15); do sleep 15; L=$(q "SELECT LastSyncDate FROM DecisionTable WHERE DeveloperName = '$t'" | jq -r '.[0].LastSyncDate'); [ "$L" != "$B0" ] && break; done; done
sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1; sleep 10
echo "real steps, local 0 (expect 374.91): $(chk)"
sf data update record -s PricebookEntry -i $(echo $E | jq -r .Id) -v "UnitPrice=$(echo $E | jq -r .UnitPrice)" --target-org target --json | jq -c '{restored: .status}'
for t in Price_Book_Entry_Decision_Table_v2 MB_PBE_FX; do sf api request rest "$API/actions/standard/refreshDecisionTable" --method POST --body "{\"inputs\":[{\"DecisionTableApiName\":\"$t\"}]}" --target-org target >/dev/null; done; sleep 60
