#!/usr/bin/env bash
# CHANGES dev (diagnosis): variant steps, reprice GBP quote 00000414, read list price, revert.  V1 rate only: ListPrice x MbFxRate.  V2 USD lookup only: ListPrice = MbFxUsdPrice
API="/services/data/v$ORG_API"
Q=$(sf data query -q "SELECT Id FROM Quote WHERE QuoteNumber = '00000414'" --target-org target --json | jq -r '.result.records[0].Id')
L0=$(sf data query -q "SELECT Product2Id, PricebookEntryId FROM QuoteLineItem WHERE QuoteId = '$Q' LIMIT 1" --target-org target --json | jq -c '.result.records[0]')
chk() { TODAY=$(date -u +%Y-%m-%d); END=$(date -u -d '+12 months -1 day' +%Y-%m-%d)
  B=$(jq -nc --arg id "$Q" --argjson l "$L0" --arg s "$TODAY" --arg en "$END" '{pricingPref: "Force", catalogRatesPref: "Skip", configurationPref: {configurationMethod: "Skip"}, taxPref: "Skip",
    graph: {graphId: "d", records: [{referenceId: "q1", record: {attributes: {type: "Quote", method: "PATCH", id: $id}, Description: "diag"}},
      {referenceId: "l1", record: {attributes: {type: "QuoteLineItem", method: "POST"}, QuoteId: "@{q1.id}", Product2Id: $l.Product2Id, PricebookEntryId: $l.PricebookEntryId, Quantity: 1, StartDate: $s, EndDate: $en, PeriodBoundary: "Anniversary", BillingFrequency: "Monthly"}}]}}')
  sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "$B" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'; sleep 8
  sf data query -q "SELECT ListPrice, UnitPrice, NetUnitPrice FROM QuoteLineItem WHERE QuoteId = '$Q' ORDER BY CreatedDate DESC LIMIT 1" --target-org target --json | jq -c '[.result.records[] | del(.attributes)]'; }
R0=$PWD; T0=$(mktemp -d); (cd $T0; sf project generate --name c >/dev/null 2>&1; cd c; sf project retrieve start --metadata "ContextDefinition:RLM_SalesTransactionContext" --target-org target >/dev/null 2>&1; python3 "$R0/scripts/usage/py/ctx_unmapped.py" "$(find . -name 'RLM_SalesTransactionContext*.xml' | head -1)" | grep -i "fx\|usd")
: 
T=$(mktemp -d)
run() { echo "######## $1"; R=$PWD; ( cd $T; rm -rf p; sf project generate --name p >/dev/null 2>&1; cd p
  sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target --json >/dev/null 2>&1
  F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1); mkdir -p d/expressionSetDefinition
  python3 "$R/scripts/usage/py/$2" "$F" d/expressionSetDefinition/RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml
  VID=$(sf data query -q "SELECT Id FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' AND IsActive = true" --target-org target --json | jq -r '.result.records[0].Id')
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=false' --target-org target --json >/dev/null
  sf project deploy start --source-dir d --target-org target --wait 30 --json | jq -c '{s: .result.status, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}'
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=true' --target-org target --json | jq -c '{activate: .status}'
  sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1 ); sleep 15; }
export FX_USD_BOOK=$(sf data query -q "SELECT Id FROM Pricebook2 WHERE Name = 'North America & Asia (USD)'" --target-org target --json | jq -r ".result.records[0].Id")
export FX_DT_ID=$(sf data query -q "SELECT Id FROM DecisionTable WHERE DeveloperName = 'MB_USD_Price_Book_Entries'" --target-org target --json | jq -r '.result.records[0].Id')
sf data query -q "SELECT DeveloperName, Status, LastSyncDate FROM DecisionTable WHERE DeveloperName = 'MB_USD_Price_Book_Entries'" --target-org target 2>&1 | grep MB_
sf api request rest "$API/actions/standard/refreshDecisionTable" --method POST --body '{"inputs":[{"DecisionTableApiName":"MB_USD_Price_Book_Entries"}]}' --target-org target | jq -c '.[0].outputValues'; sleep 60
sf data query -q "SELECT DeveloperName, Status, LastSyncDate FROM DecisionTable WHERE DeveloperName = 'MB_USD_Price_Book_Entries'" --target-org target 2>&1 | grep MB_
run "revert" fx_pp_revert.py
FX_FILTER_TAG=Product FX_NO_RATE=1 FX_FORMULA='MbFxUsdPrice + 1000' run "V6b own USD table (no currency column)" fx_pp_patch.py; echo "V6b (expect 1499): $(chk)"
run "revert" fx_pp_revert.py; echo "final (no FX steps): $(chk)"
