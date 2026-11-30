#!/usr/bin/env bash
# CHANGES dev test data: the four billing-arrangement checks for the payer design (MR-158) on order billing schedule group 9Wshm0000004YW9CAM
API="/services/data/v$ORG_API"; GID=9Wshm0000004YW9CAM
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end)'; }
ax() { sf apex run --file "$1" --target-org target --json 2>&1 | jq -r '.result.logs // .message' | grep USER_DEBUG | grep -o 'BAR .*' | head -1; }
setarr() { sed "s/ARRNAME/$1/" scripts/usage/apex/billarr_set.apex > /tmp/set.apex; ax /tmp/set.apex; }
gen() { BS=$(q "SELECT Id FROM BillingSchedule WHERE BillingScheduleGroupId = '$GID'" | jq -c '[.[].Id]')
  sf api request rest "$API/commerce/invoicing/invoices/collection/actions/generate" --method POST --body "{\"billingScheduleIds\":$BS,\"action\":\"Draft\",\"invoiceDate\":\"$1\",\"targetDate\":\"$1\"}" --target-org target 2>&1 | jq -c '{success, e: (.errors[0].message // "")[0:160]}'; }
invs() { q "SELECT DocumentNumber, Status, BillingAccount.Name, BillingArrangement.Name, BillingArrangementVerNumber, TotalAmount, CreatedDate FROM Invoice WHERE Id IN (SELECT InvoiceId FROM InvoiceLine WHERE BillingSchedule.BillingScheduleGroupId = '$GID') ORDER BY CreatedDate"; }
sched() { q "SELECT Status, NextBillingDate, BilledAmount, TotalAmount FROM BillingSchedule WHERE BillingScheduleGroupId = '$GID'"; }
echo "== CHECK 2: change the arrangement after the first invoice, then bill the next period"
I11=$(q "SELECT Id FROM Invoice WHERE DocumentNumber = 'DOC-000000011'" | jq -r '.[0].Id')
echo "POST APEX $(ax scripts/usage/apex/inv_post.apex)"
[ "$(q "SELECT Status FROM Invoice WHERE Id = '$I11'" | jq -r '.[0].Status')" != Posted ] && echo "POST API $(sf api request rest "$API/commerce/invoicing/invoices/collection/actions/post" --method POST --body "{\"invoiceIds\":[\"$I11\"]}" --target-org target 2>&1 | jq -c . | cut -c1-300)"
sleep 30; echo "DOC-11 $(q "SELECT Status FROM Invoice WHERE Id = '$I11'")"
echo "SCHEDULE AFTER POST $(sched)"
echo "DOC-9 $(q "SELECT DocumentNumber, Status, BillingAccount.Name FROM Invoice WHERE DocumentNumber = 'DOC-000000009'")"
echo "$(setarr 'MB Split 60-40')"
echo "BSG NOW $(q "SELECT BillingArrangement.Name FROM BillingScheduleGroup WHERE Id = '$GID'")"
NEXT=$(sched | jq -r '.[0].NextBillingDate'); [ "$NEXT" = 2026-11-25 ] && NEXT=2026-12-25; echo "next period $NEXT"
echo "GENERATE NEXT $(gen $NEXT)"; sleep 60
echo "INVOICES $(invs)"
echo "== CHECK 3: can flows run on Billing Schedule Group"
echo "ENTITY $(q "SELECT QualifiedApiName, IsTriggerable, IsProcessEnabled FROM EntityDefinition WHERE QualifiedApiName IN ('BillingScheduleGroup','BillingSchedule','Order')")"
echo "== CHECK 4: usage billing schedules and their groups"
echo "USAGE BS $(q "SELECT BillingScheduleGroupId, BillingScheduleGroup.BillingArrangementId, Status, ReferenceEntity.Name, BillingAccount.Name FROM BillingSchedule WHERE ReferenceEntityId IN (SELECT Id FROM Order WHERE OrderNumber = '00000125')")"
