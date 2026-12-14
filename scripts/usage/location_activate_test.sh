#!/usr/bin/env bash
# CHANGES QA: deploy MB_Location_Order_Activate, then full Closed Won test (new opportunity) and wait for activation
B=deploy/qlg/main/default
echo "DEPLOY $(sf project deploy start --source-dir $B/flows/MB_Location_Order_Activate_Run.flow-meta.xml --source-dir $B/flows/MB_Location_Order_Activate.flow-meta.xml --source-dir $B/flows/MB_Location_Order_Activate_Retry.flow-meta.xml --target-org target --wait 30 --json 2>&1 | jq -c '{status: .result.status, err: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}')"
./scripts/usage/won_by_group_test.sh
QUOTE=$(sf data query --query "SELECT Id FROM Quote WHERE Name='Location Won Test' ORDER BY CreatedDate DESC LIMIT 1" --target-org target --json | jq -r '.result.records[0].Id')
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
for i in 1 2 3 4 5 6 7; do sleep 60; S=$(q "SELECT OrderNumber, Status FROM Order WHERE QuoteId='$QUOTE'"); echo "T+$((i+2))min $S"; echo "$S" | grep -q Draft || break; done
echo "FINAL $(q "SELECT OrderNumber, Status, Account.Name, Billing_Account__r.Name, Contract.ContractNumber, Contract.Account.Name, Contract.Status FROM Order WHERE QuoteId='$QUOTE' ORDER BY OrderNumber")"
echo "TASKS $(q "SELECT What.Name, Subject, Status, Description FROM Task WHERE WhatId IN (SELECT Id FROM Order WHERE QuoteId='$QUOTE')")"
sleep 60
echo "ASSETS $(q "SELECT Name, Account.Name FROM Asset WHERE AccountId IN ('001i800000DPUcxAAH','001i800000DObOlAAL') AND CreatedDate = TODAY AND LastModifiedDate >= LAST_N_DAYS:1 ORDER BY CreatedDate DESC LIMIT 4")"
echo "BS $(q "SELECT BillingScheduleNumber, Status, BillingScheduleGroup.BillingArrangement.Name, Location_Account__r.Name FROM BillingSchedule WHERE ReferenceEntityId IN (SELECT Id FROM Order WHERE QuoteId='$QUOTE') LIMIT 4")"
