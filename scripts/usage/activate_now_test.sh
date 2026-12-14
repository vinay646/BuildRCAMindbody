#!/usr/bin/env bash
# CHANGES QA: deploy Add Locations (empty message), MB_Location_Order_Activate_Now, deactivate MB_Location_Order_Activate; full Closed Won test timing activation
B=deploy/qlg/main/default
res() { jq -c '{status: .result.status, err: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | "\(.fullName): \(.problem)"]}' 2>/dev/null; }
echo "DEPLOY $(sf project deploy start --source-dir $B/flows/MB_Quote_Add_Locations.flow-meta.xml --source-dir $B/flows/MB_Location_Order_Activate_Now.flow-meta.xml --source-dir $B/flowDefinitions --target-org target --wait 30 --json 2>&1 | res)"
echo "ACTIVE $(sf data query --use-tooling-api --query "SELECT DeveloperName, ActiveVersion.VersionNumber, LatestVersion.VersionNumber FROM FlowDefinition WHERE DeveloperName LIKE 'MB_Location_Order_Activate%'" --target-org target --json | jq -c '[.result.records[] | {n: .DeveloperName, active: .ActiveVersion.VersionNumber, latest: .LatestVersion.VersionNumber}]')"
./scripts/usage/won_by_group_test.sh
QUOTE=$(sf data query --query "SELECT Id FROM Quote WHERE Name='Location Won Test' ORDER BY CreatedDate DESC LIMIT 1" --target-org target --json | jq -r '.result.records[0].Id')
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
for i in $(seq 1 16); do S=$(q "SELECT OrderNumber, Status, CreatedDate, ActivatedDate FROM Order WHERE QuoteId='$QUOTE'"); echo "POLL $(date -u +%H:%M:%S) $S"; [ "$(echo "$S" | jq '[.[] | select(.Status=="Activated")] | length')" = "2" ] && break; sleep 15; done
echo "FINAL $(q "SELECT OrderNumber, Status, CreatedDate, ActivatedDate, Account.Name, Contract.ContractNumber, Contract.Account.Name, Contract.Status FROM Order WHERE QuoteId='$QUOTE' ORDER BY OrderNumber")"
echo "TASKS $(q "SELECT What.Name, Subject, Status, Description FROM Task WHERE WhatId IN (SELECT Id FROM Order WHERE QuoteId='$QUOTE')")"
