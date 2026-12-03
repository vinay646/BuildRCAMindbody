#!/usr/bin/env bash
# CHANGES the org (diagnosis, ends with the real FX steps re-applied): new GBP quote per check, line list price under variant formulas
R=$PWD; API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
DT=$(q "SELECT Id FROM DecisionTable WHERE DeveloperName = 'MB_PBE_FX'" | jq -r '.[0].Id')
E=$(q "SELECT Id, Product2Id, Pricebook2Id, UnitPrice, MB_USD_List_Price__c FROM PricebookEntry WHERE CurrencyIsoCode = 'GBP' AND IsActive = true AND Product2.ProductCode = 'MB-ULT' AND ProductSellingModel.Name = 'Term Monthly' AND Pricebook2.MB_FX_Source_Pricebook__c != null LIMIT 1" | jq -c '.[0]'); echo "entry $E"
ACC=$(q "SELECT AccountId FROM Quote WHERE CurrencyIsoCode = 'GBP' AND CalculationStatus IN ('CompletedWithPricing','CompletedWithTax') ORDER BY LastModifiedDate DESC LIMIT 1" | jq -r '.[0].AccountId')
TODAY=$(date -u +%Y-%m-%d); END=$(date -u -d '+12 months -1 day' +%Y-%m-%d)
chk() { OPP=$(sf data create record -s Opportunity -v "Name='FX Diag GBP' AccountId=$ACC StageName=Prospecting CloseDate=$TODAY Pricebook2Id=$(echo $E | jq -r .Pricebook2Id) CurrencyIsoCode=GBP" --target-org target --json | jq -r '.result.id // .message')
  QU=$(sf data create record -s Quote -v "Name='FX Diag GBP' OpportunityId=$OPP Pricebook2Id=$(echo $E | jq -r .Pricebook2Id) StartDate=$TODAY RLM_TermMonths__c=12" --target-org target --json | jq -r '.result.id // .message')
  B=$(jq -nc --arg id "$QU" --argjson e "$E" --arg s "$TODAY" --arg en "$END" '{pricingPref: "Force", catalogRatesPref: "Skip", configurationPref: {configurationMethod: "Skip"}, taxPref: "Skip",
    graph: {graphId: "d", records: [{referenceId: "q1", record: {attributes: {type: "Quote", method: "PATCH", id: $id}, Description: "diag"}},
      {referenceId: "l1", record: {attributes: {type: "QuoteLineItem", method: "POST"}, QuoteId: "@{q1.id}", Product2Id: $e.Product2Id, PricebookEntryId: $e.Id, Quantity: 1, StartDate: $s, EndDate: $en, PeriodBoundary: "Anniversary", BillingFrequency: "Monthly"}}]}}')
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
echo "real steps (local 429): $(chk)"
pp fx_pp_revert.py; FX_DIAG='MbFxRate * 1000' pp fx_pp_patch2.py; echo "rate x 1000 (expect 751.31): $(chk)"
pp fx_pp_revert.py; FX_DIAG='MbFxUsdPrice + 1000' pp fx_pp_patch2.py; echo "USD + 1000 (expect 1499): $(chk)"
pp fx_pp_revert.py; pp fx_pp_patch2.py; echo "real steps back: $(chk)"
