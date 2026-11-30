#!/usr/bin/env bash
# CREATES test data in dev: tests the MR-158 payer flows. New Self-Pay parent + Parent-Pay location, order activated
# (payer_exp.sh), then: arrangement set on the order's billing schedule groups, invoice goes to the parent;
# location switched to Self-Pay clears it; switched back to Parent-Pay repoints it.
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end)'; }
if [ -n "$CHILD" ]; then child=$CHILD; parent=$(q "SELECT ParentId FROM Account WHERE Id = '$child'" | jq -r '.[0].ParentId'); else
OUT=$(./scripts/usage/payer_exp.sh 2>&1); echo "$OUT" | grep -v '^IDS'
eval "$(echo "$OUT" | grep '^IDS' | sed 's/^IDS //')"; fi
for _ in 1 2 3 4 5 6 7 8 9 10; do order=$(q "SELECT Id FROM Order WHERE AccountId = '$child' AND Status = 'Activated' ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].Id // empty'); [ -n "$order" ] && break; sleep 15; done
echo "parent=$parent child=$child order=$order $(q "SELECT OrderNumber, Status FROM Order WHERE Id = '$order'")"
grp() { q "SELECT Id, BillingArrangement.Name, BillingArrangement.Status FROM BillingScheduleGroup WHERE Id IN (SELECT BillingScheduleGroupId FROM BillingSchedule WHERE ReferenceEntityId = '$order')"; }
for _ in 1 2 3 4 5 6 7 8; do sleep 15; G=$(grp); echo "$G" | grep -q 'Bill to' && break; done
echo "== FLOW 2 groups: $G"
echo "QUOTE OVERRIDE $(q "SELECT Payer_Override__r.Name, Payer_Override_Reason__c FROM Quote WHERE Id IN (SELECT QuoteId FROM Order WHERE Id = '$order')")"
echo "ARRANGEMENT $(q "SELECT BillingArrangement.Name, BillingArrangement.Status, Account.Name, BillingAccount.Name, BillingPercentage FROM BillingArrangementLine WHERE AccountId = '${OVERRIDE:-$parent}'")"
echo "BILLING ACCOUNT $(q "SELECT Name, BillToContact.Name, PrimaryBillAddrCity, PaymentTerm.Name FROM BillingAccount WHERE AccountId = '$parent'")"
echo "FLOW ERRORS $(q "SELECT FlowVersionView.FlowDefinitionView.ApiName, ErrorMessage FROM FlowInterviewLog WHERE CreatedDate = TODAY AND InterviewStatus = 'Error' ORDER BY CreatedDate DESC LIMIT 3" 2>/dev/null)"
BS=$(q "SELECT Id FROM BillingSchedule WHERE ReferenceEntityId = '$order'" | jq -c '[.[].Id]'); d=$(date -u +%Y-%m-%d)
echo "GENERATE $(sf api request rest "$API/commerce/invoicing/invoices/collection/actions/generate" --method POST --body "{\"billingScheduleIds\":$BS,\"action\":\"Draft\",\"invoiceDate\":\"$d\",\"targetDate\":\"$d\"}" --target-org target 2>&1 | jq -c '{success, e: (.errors[0].message // "")[0:150]}')"
sleep 60
echo "INVOICE $(q "SELECT DocumentNumber, Status, BillingAccount.Name, BillingArrangement.Name, TotalAmount FROM Invoice WHERE Id IN (SELECT InvoiceId FROM InvoiceLine WHERE BillingSchedule.ReferenceEntityId = '$order')")"
echo "== FLOW 3a location -> Self-Pay"
sf data update record --sobject Account --record-id $child --values "Payer_Type__c=Self-Pay" --target-org target --json | jq -c '{status, message}'
sleep 45; echo "resolved payer $(q "SELECT Resolved_Payer__r.Name FROM Account WHERE Id = '$child'") groups $(grp)"
echo "== FLOW 3b location -> Parent-Pay"
sf data update record --sobject Account --record-id $child --values "Payer_Type__c=Parent-Pay" --target-org target --json | jq -c '{status, message}'
sleep 45; echo "resolved payer $(q "SELECT Resolved_Payer__r.Name FROM Account WHERE Id = '$child'") groups $(grp)"
