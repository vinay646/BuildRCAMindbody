#!/usr/bin/env bash
# CHANGES dev: FX decision table (deploy + refresh), wait for it to load, FX pricing steps with auto-rollback, FX quote test
sf project deploy start --source-dir deploy/fx-dt --target-org target --wait 30 --json | jq -c '{s: .result.status, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}'
sf api request rest "/services/data/v$ORG_API/actions/standard/refreshDecisionTable" --method POST --body '{"inputs":[{"DecisionTableApiName":"MB_USD_PBE"}]}' --target-org target | jq -c '.[0].outputValues'
for i in 1 2 3 4 5 6; do sleep 20; s=$(sf data query -q "SELECT Status, LastSyncDate FROM DecisionTable WHERE DeveloperName = 'MB_USD_PBE'" --target-org target --json | jq -c '.result.records[0] | {Status, LastSyncDate}'); echo "dt $s"; echo "$s" | grep -q '"LastSyncDate":"2' && break; done
./scripts/usage/fx_pp_apply.sh && ./scripts/usage/fx_test.sh
