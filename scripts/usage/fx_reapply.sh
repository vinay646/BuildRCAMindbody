#!/usr/bin/env bash
# CHANGES the org: removes the FX pricing steps, re-adds them in the new order (USD lookup before the standard list price), checks pricing (auto-rollback), runs the FX test
R=$(pwd); API="/services/data/v$ORG_API"
DT=$(sf data query -q "SELECT Id FROM DecisionTable WHERE DeveloperName = 'MB_PBE_FX'" --target-org target --json | jq -r '.result.records[0].Id')
echo "MB_PBE_FX active: $(sf data update record -s DecisionTable -i $DT -v 'Status=Active' --target-org target --json | jq -c '{status, message}')"
sf api request rest "$API/actions/standard/refreshDecisionTable" --method POST --body '{"inputs":[{"DecisionTableApiName":"MB_PBE_FX"}]}' --target-org target | jq -c '.[0].outputValues'; sleep 90
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
pp() { rm -rf d; sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target --json >/dev/null 2>&1
  F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1); mkdir -p d/expressionSetDefinition
  FX_DT_ID=$DT python3 "$R/scripts/usage/py/$1" "$F" d/expressionSetDefinition/RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml || return 1
  VID=$(sf data query -q "SELECT Id FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' AND IsActive = true" --target-org target --json | jq -r '.result.records[0].Id')
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=false' --target-org target --json >/dev/null
  sf project deploy start --source-dir d --target-org target --wait 30 --json 2>&1 | tee pd.json | jq -c '{status: .result.status, errors: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}'
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=true' --target-org target --json >/dev/null
  sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1; sleep 15; grep -q '"status": *"Succeeded"' pd.json; }
try() { sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"catalogRatesPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"d\",\"records\":[{\"referenceId\":\"q\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$1\"},\"Description\":\"fx check\"}}]}}" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'; }
QT=$(sf data query -q "SELECT Id FROM Quote WHERE CalculationStatus IN ('CompletedWithPricing','CompletedWithTax') AND Status = 'Draft' ORDER BY LastModifiedDate DESC LIMIT 1" --target-org target --json | jq -r '.result.records[0].Id')
echo "remove: $(pp fx_pp_revert.py >/dev/null 2>&1; echo done)"
if pp fx_pp_patch2.py; then r=$(try $QT); echo "CHECK $r"; echo "$r" | grep -q '"isSuccess":true' || { echo ROLLBACK; pp fx_pp_revert.py; exit 1; }; else echo "NOT DEPLOYED"; exit 1; fi
cd "$R"; ./scripts/usage/fx_test2.sh
