#!/usr/bin/env bash
# READ ONLY: state of orders 00000403/404 after the automatic location activation
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "ORDERS $(q "SELECT OrderNumber, Status, ActivatedDate, Account.Name, Billing_Account__r.Name, Contract.ContractNumber, Contract.Account.Name, Contract.Status, Contract.ContractTerm FROM Order WHERE OrderNumber IN ('00000403','00000404')")"
echo "TASKS $(q "SELECT What.Name, Subject, Status, Description FROM Task WHERE What.Name IN ('00000403','00000404')")"
echo "BS $(q "SELECT BillingScheduleNumber, Status, BillingScheduleGroup.BillingArrangement.Name, Location_Account__r.Name FROM BillingSchedule WHERE ReferenceEntityId IN (SELECT Id FROM Order WHERE OrderNumber IN ('00000403','00000404')) LIMIT 4")"
