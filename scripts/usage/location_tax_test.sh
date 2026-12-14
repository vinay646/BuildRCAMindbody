#!/usr/bin/env bash
# CHANGES QA: deploy MbOrderTax + updated MB_Location_Order_Activate_Run; full Closed Won test (Downtown = Texas, Uptown = New York test address)
B=deploy/qlg/main/default
res() { jq -c '{status: .result.status, err: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | "\(.fullName): \(.problem)"]}' 2>/dev/null; }
echo "DEPLOY FIELD $(sf project deploy start --source-dir $B/objects/Order --source-dir $B/permissionsets --target-org target --wait 30 --json 2>&1 | res)"
echo "DEPLOY FLOW $(sf project deploy start --source-dir $B/flows/MB_Location_Order_Activate_Run.flow-meta.xml --source-dir $B/flows/MB_Location_Order_Activate_Now.flow-meta.xml --target-org target --wait 30 --json 2>&1 | res)"
./scripts/usage/won_by_group_test.sh
QUOTE=$(sf data query --query "SELECT Id FROM Quote WHERE Name='Location Won Test' ORDER BY CreatedDate DESC LIMIT 1" --target-org target --json | jq -r '.result.records[0].Id')
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
for i in $(seq 1 16); do S=$(q "SELECT OrderNumber, Status FROM Order WHERE QuoteId='$QUOTE'"); echo "POLL $(date -u +%H:%M:%S) $S"; [ "$(echo "$S" | jq '[.[] | select(.Status=="Activated")] | length')" = "2" ] && break; sleep 15; done
echo "QUOTE TAX $(q "SELECT QuoteNumber, ShippingState, TotalAmount, TotalTaxAmount FROM Quote WHERE Id='$QUOTE'")"
echo "ORDERS $(q "SELECT OrderNumber, Status, ActivatedDate, CreatedDate, MB_Location_Tax_Recalculated__c, Account.Name, ShippingCity, ShippingState, TotalAmount, TotalTaxAmount, Contract.ContractNumber FROM Order WHERE QuoteId='$QUOTE' ORDER BY OrderNumber")"
echo "TAXLINES $(q "SELECT OrderItem.Order.OrderNumber, OrderItem.Product2.ProductCode, Amount, Rate FROM OrderItemTaxLineItem WHERE OrderItem.Order.QuoteId='$QUOTE' AND Amount > 0")"
echo "CONTRACTS $(q "SELECT ContractNumber, Status, Account.Name, CreatedDate FROM Contract WHERE CreatedDate = TODAY AND Account.Name LIKE 'Groups Test%town 12120545' ORDER BY CreatedDate DESC LIMIT 6")"
echo "TASKS $(q "SELECT What.Name, Subject, Status, Description FROM Task WHERE WhatId IN (SELECT Id FROM Order WHERE QuoteId='$QUOTE')")"
