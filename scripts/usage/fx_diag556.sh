#!/usr/bin/env bash
# CHANGES the org for a few minutes: FX formula outputs the rate, then the USD price, on 00000556; restores the procedure at the end
R=$(pwd); API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
try() { sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"catalogRatesPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"d\",\"records\":[{\"referenceId\":\"q\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$1\"},\"Description\":null}}]}}" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'; }
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target --json >/dev/null 2>&1
F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1); cp "$F" $T/backup.xml
deploy() { rm -rf d; mkdir -p d/expressionSetDefinition; cp "$1" d/expressionSetDefinition/RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml
  VID=$(sf data query -q "SELECT Id FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' AND IsActive = true" --target-org target --json | jq -r '.result.records[0].Id')
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=false' --target-org target --json >/dev/null
  sf project deploy start --source-dir d --target-org target --wait 30 --json > pd.json 2>&1; echo "deploy $(jq -c '.result.status' pd.json)"
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=true' --target-org target --json >/dev/null
  sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1; sleep 20; }
G=0Q0i80000009jKTCAY
for d in "MbFxRate * 1000" "MbFxUsdPrice + 0.01" "77"; do
  DIAG="$d" python3 "$R/scripts/usage/py/fx_pp_diag.py" $T/backup.xml $T/diag.xml || continue
  deploy $T/diag.xml; r=$(try $G); sleep 8
  echo "DIAG [$d] $r -> $(q "SELECT Product2.ProductCode, ListPrice, UnitPrice FROM QuoteLineItem WHERE QuoteId = '$G' AND ParentQuoteLineItemId = null")"
done
deploy $T/backup.xml; echo "RESTORED $(try $G)"
