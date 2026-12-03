#!/usr/bin/env bash
# CHANGES dev (diagnosis): variant steps, reprice GBP quote 00000414, read list price, revert.  V1 rate only: ListPrice x MbFxRate.  V2 USD lookup only: ListPrice = MbFxUsdPrice
API="/services/data/v$ORG_API"
Q=$(sf data query -q "SELECT Id FROM Quote WHERE QuoteNumber = '00000414'" --target-org target --json | jq -r '.result.records[0].Id')
chk() { sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"catalogRatesPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"d\",\"records\":[{\"referenceId\":\"q\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$Q\"},\"Description\":\"diag $RANDOM\"}}]}}" --target-org target 2>&1 | jq -c '{isSuccess}'; sleep 8
  sf data query -q "SELECT ListPrice, UnitPrice, NetUnitPrice FROM QuoteLineItem WHERE QuoteId = '$Q'" --target-org target --json | jq -c '[.result.records[] | del(.attributes)]'; }
echo "current (full FX steps live): $(chk)"
./scripts/usage/fx_pp_apply.sh >/dev/null 2>&1; echo
T=$(mktemp -d)
run() { echo "######## $1"; ( cd $T; rm -rf p; sf project generate --name p >/dev/null 2>&1; cd p
  sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target --json >/dev/null 2>&1
  F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1); mkdir -p d/expressionSetDefinition
  python3 "$OLDPWD/scripts/usage/py/$2" "$F" d/expressionSetDefinition/RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml
  VID=$(sf data query -q "SELECT Id FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' AND IsActive = true" --target-org target --json | jq -r '.result.records[0].Id')
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=false' --target-org target --json >/dev/null
  sf project deploy start --source-dir d --target-org target --wait 30 --json | jq -c '{s: .result.status, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}'
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=true' --target-org target --json | jq -c '{activate: .status}'
  sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1 ); sleep 15; }
export FX_USD_BOOK=$(sf data query -q "SELECT Id FROM Pricebook2 WHERE Name = 'North America & Asia (USD)'" --target-org target --json | jq -r ".result.records[0].Id")
export FX_DT_ID=$(sf data query -q "SELECT Id FROM DecisionTable WHERE DeveloperName = 'MB_USD_Price_Book_Entries'" --target-org target --json | jq -r '.result.records[0].Id')
run "revert" fx_pp_revert.py
FX_ONLY=conv FX_FILTER_TAG=MbFxRate FX_NO_RATE=1 FX_FORMULA='ROUND(ListPrice * MbFxRate, 2)' run "V1 rate only" fx_pp_patch.py; echo "V1 (expect 429 x 0.751313 = 322.31): $(chk)"
run "revert" fx_pp_revert.py
FX_NO_RATE=1 FX_FORMULA='MbFxUsdPrice' run "V2 USD lookup only" fx_pp_patch.py; echo "V2 (expect 499): $(chk)"
run "revert" fx_pp_revert.py
FX_STD_DT=1 FX_NO_RATE=1 FX_FORMULA='MbFxUsdPrice' run "V3 USD lookup with standard table" fx_pp_patch.py; echo "V3 (std table, expect 499 or none): $(chk)"
run "revert" fx_pp_revert.py; echo "final (no FX steps): $(chk)"
