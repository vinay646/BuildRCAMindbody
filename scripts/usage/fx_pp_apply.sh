#!/usr/bin/env bash
# CHANGES the org: deploys the MB USD Price Book Entries decision table, adds the FX steps to the active pricing procedure,
# checks pricing on a quote; if pricing fails it removes the FX steps again (auto-rollback).
set -uo pipefail
R=$(pwd); API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
echo "== decision table"; [ -n "$(sf data query -q "SELECT Id FROM DecisionTable WHERE DeveloperName = 'MB_USD_Price_Book_Entries'" --target-org target --json | jq -r ".result.records[0].Id // empty")" ] || sf project deploy start --source-dir deploy/fx-dt --target-org target --wait 30 --json | jq -c '{s: .result.status, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}'
export FX_USD_BOOK=$(sf data query -q "SELECT Id FROM Pricebook2 WHERE Name = 'North America & Asia (USD)'" --target-org target --json | jq -r ".result.records[0].Id"); echo "usd book $FX_USD_BOOK"
export FX_DT_ID=$(q "SELECT Id FROM DecisionTable WHERE DeveloperName = 'MB_USD_Price_Book_Entries'" | jq -r '.[0].Id'); echo "dt $FX_DT_ID"
[ "$FX_DT_ID" = null ] && exit 1
sf api request rest "$API/actions/standard/refreshDecisionTable" --method POST --body "{\"inputs\":[{\"DecisionTableApiName\":\"MB_USD_Price_Book_Entries\"}]}" --target-org target 2>&1 | tr -d '\n' | head -c 300; echo
sleep 20
run_pp() { T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
  sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target --json >/dev/null 2>&1
  F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1)
  mkdir -p d/expressionSetDefinition; python3 "$R/scripts/usage/py/$1" "$F" d/expressionSetDefinition/RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml || { cd "$R"; return 1; }
  VER=$(python3 -c "import re;x=open('$F').read();print([re.search(r'<versionNumber>(\d+)',v).group(1) for v in re.findall(r'<versions>.*?</versions>',x,re.S) if '<status>Active</status>' in v][0])")
  VID=$(sf data query -q "SELECT Id FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' AND VersionNumber = $VER" --target-org target --json | jq -r '.result.records[0].Id')
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=false' --target-org target --json >/dev/null
  sf project deploy start --source-dir d --target-org target --wait 30 --json | tee /tmp/ppdeploy.json | jq -c '{s: .result.status, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}'
  cd "$R"; ./scripts/usage/activate_version.sh $VER | tail -1; sleep 15; }
try() { sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"catalogRatesPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"d\",\"records\":[{\"referenceId\":\"q\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$1\"},\"Description\":\"fx check\"}}]}}" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'; }
echo "== pricing steps"; run_pp fx_pp_patch.py
QT=$(q "SELECT Id FROM Quote WHERE CalculationStatus IN ('CompletedWithPricing','CompletedWithTax') AND Status = 'Draft' ORDER BY LastModifiedDate DESC LIMIT 1" | jq -r '.[0].Id')
r=$(try $QT); echo "CHECK pricing on $QT: $r"
if ! echo "$r" | grep -q '"isSuccess":true'; then echo "== ROLLBACK"; run_pp fx_pp_revert.py; echo "after rollback: $(try $QT)"; exit 1; fi
grep -q "\"status\": *\"Succeeded\"" /tmp/ppdeploy.json && { echo "FX STEPS LIVE"; [ -n "${FX_ONLY:-}" ] && { echo "diag: reverting"; run_pp fx_pp_revert.py; }; true; } || { echo "FX STEPS NOT DEPLOYED"; exit 1; }
