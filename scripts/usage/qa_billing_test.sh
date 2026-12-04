#!/usr/bin/env bash
# Read-only: billing arrangement + billing schedule checks on recent activated orders in QA
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
O=$(q "SELECT Id, OrderNumber, Status, Account.Name, Account.Payer_Type__c, Account.Resolved_Payer__r.Name, Billing_Account__r.Name, BillToContactId, ActivatedDate, CurrencyIsoCode FROM Order WHERE Status = 'Activated' ORDER BY ActivatedDate DESC LIMIT 8")
echo "ORDERS $O"
for id in $(echo "$O" | jq -r '.[].Id'); do
  n=$(echo "$O" | jq -r --arg i $id '.[] | select(.Id==$i) | .OrderNumber')
  echo "O $n BA $(q "SELECT Id, Name, Status, BillingAccount.Name FROM BillingArrangement WHERE OrderId = '$id'" 2>/dev/null)"
  echo "O $n BAL $(q "SELECT COUNT(Id) c FROM BillingArrangementLine WHERE BillingArrangement.OrderId = '$id'" 2>/dev/null)"
  echo "O $n ITEMS $(q "SELECT COUNT(Id) c FROM OrderItem WHERE OrderId = '$id'")"
  echo "O $n BSG $(q "SELECT Id, BillingAccount.Name, BillToContactId, BillingArrangementId, Status FROM BillingScheduleGroup WHERE ReferenceEntityId = '$id' OR ReferenceEntity.Id = '$id' LIMIT 5" 2>/dev/null)"
  echo "O $n BS $(q "SELECT COUNT(Id) c, MIN(BillingScheduleStartDate) s, MIN(Status) st FROM BillingSchedule WHERE ReferenceEntityId IN (SELECT Id FROM OrderItem WHERE OrderId = '$id')" 2>/dev/null)"
done
echo "BSFIELDS $(sf sobject describe --sobject BillingSchedule --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Reference|Status|BillingAccount|StartDate|Arrangement")) | .name]')"
echo "BSGFIELDS $(sf sobject describe --sobject BillingScheduleGroup --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Reference|Status|BillingAccount|Arrangement")) | .name]')"
echo "BAFIELDS $(sf sobject describe --sobject BillingArrangement --target-org target --json 2>&1 | jq -c '[.result.fields[]? | .name]')"
echo "RECENT_BS $(q "SELECT CreatedDate FROM BillingSchedule ORDER BY CreatedDate DESC LIMIT 1") RECENT_BA $(q "SELECT CreatedDate FROM BillingArrangement ORDER BY CreatedDate DESC LIMIT 1" 2>/dev/null)"
