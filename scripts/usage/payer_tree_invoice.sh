#!/usr/bin/env bash
# CREATES draft invoices in dev: invoices the payer hierarchy test orders (accounts "Tree % 11301034") in one run
API="/services/data/v$ORG_API"; S=11301034; D=$(date -u +%Y-%m-%d)
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end)'; }
echo "SCHEDULES $(q "SELECT Id, BillingAccount.Name, Status, NextBillingDate, BillingScheduleGroup.BillingArrangement.Name FROM BillingSchedule WHERE BillingAccount.Name LIKE 'Tree % $S'" | jq -c '[.[] | [.BillingAccount.Name, .Status, .NextBillingDate, (.BillingScheduleGroup.BillingArrangement.Name // "none")]]')"
for id in $(q "SELECT Id FROM BillingSchedule WHERE BillingAccount.Name LIKE 'Tree % $S'" | jq -r '.[].Id'); do
  echo "GENERATE $id $(sf api request rest "$API/commerce/invoicing/invoices/collection/actions/generate" --method POST --body "{\"billingScheduleIds\":[\"$id\"],\"action\":\"Draft\",\"invoiceDate\":\"$D\",\"targetDate\":\"$D\"}" --target-org target 2>&1 | jq -c '{success}' 2>/dev/null)"
done
sleep 90
echo "INVOICES $(q "SELECT DocumentNumber, BillingAccount.Name, BillingArrangement.Name, TotalAmount, (SELECT BillingSchedule.BillingAccount.Name FROM InvoiceLines) FROM Invoice WHERE Id IN (SELECT InvoiceId FROM InvoiceLine WHERE BillingSchedule.BillingAccount.Name LIKE 'Tree % $S') ORDER BY BillingAccount.Name" | jq -c '[.[] | {doc: .DocumentNumber, to: .BillingAccount.Name, arr: (.BillingArrangement.Name // "none"), total: .TotalAmount, lines_for: [.InvoiceLines.records[].BillingSchedule.BillingAccount.Name]}]')"
