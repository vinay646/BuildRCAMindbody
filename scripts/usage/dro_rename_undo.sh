#!/usr/bin/env bash
# CHANGES the org: undo the group rename, close the test plan, and restore the original workspace's group links
for p in "13oi80000001zZJAAY:Low and Medium Risk Accounts" "13oi80000001zZKAAY:High Risk Accounts"; do id=${p%%:*}; n=${p#*:}; echo "RENAME_BACK $id $(sf data update record -s FulfillmentStepDefinitionGroup -i $id -v "Name='$n'" --target-org target --json | jq -c .status)"; done
echo "CLOSE $(sf data update record -s CollectionPlan -i 1Eui80000000lrlCAA -v 'IsClosed=true' --target-org target --json | jq -c .status)"
for g in 13oi80000001zZJAAY 13oi80000001zZKAAY; do echo "RELINK $g $(sf data create record -s FulfillmentWorkspaceItem -v "FulfillmentWorkspaceId=16hi80000007XVVAA2 FulfillmentStepDefinitionGroupId=$g" --target-org target --json | jq -c '{status, message}')"; done
