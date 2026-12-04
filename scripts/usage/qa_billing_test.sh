#!/usr/bin/env bash
# Read-only: billing arrangement + billing schedule checks on recent activated orders in QA
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "ACCF $(sf sobject describe --sobject Account --target-org target --json | jq -c '[.result.fields[] | select(.name|test("(?i)payer")) | .name]')"
O=$(q "SELECT Id, OrderNumber, Status, AccountId, Account.Name, Billing_Account__c, Billing_Account__r.Name, BillToContactId, ActivatedDate, CurrencyIsoCode, TotalAmount FROM Order WHERE Status = 'Activated' ORDER BY ActivatedDate DESC LIMIT 8")
echo "ORDERS $O"
for id in $(echo "$O" | jq -r '.[]?.Id'); do
  n=$(echo "$O" | jq -r --arg i $id '.[] | select(.Id==$i) | .OrderNumber')
  echo "O $n ITEMS $(q "SELECT COUNT(Id) c FROM OrderItem WHERE OrderId = '$id'") BA $(q "SELECT Id, Name, Status, Main_Account__r.Name, CreatedDate FROM BillingArrangement WHERE Order__c = '$id'") BSG $(q "SELECT COUNT(Id) c, COUNT(BillingArrangementId) withBA, COUNT(BillingAccountId) withAcct FROM BillingScheduleGroup WHERE ReferenceEntityId = '$id'") BS $(q "SELECT Status, COUNT(Id) c, MIN(BillingScheduleStartDate) s FROM BillingSchedule WHERE ReferenceEntityId = '$id' GROUP BY Status") BSACCT $(q "SELECT BillingAccount.Name n, COUNT(Id) c FROM BillingSchedule WHERE ReferenceEntityId = '$id' GROUP BY BillingAccount.Name")"
done
echo "BATOTAL $(q "SELECT Status, COUNT(Id) c FROM BillingArrangement GROUP BY Status") BALINES $(q "SELECT COUNT(Id) c FROM BillingArrangementLine" 2>&1 | head -c 200)"
echo "ERRLOG $(q "SELECT CreatedDate, ErrorMessage, PrimaryRecordId FROM RevenueTransactionErrorLog WHERE CreatedDate = LAST_N_DAYS:3 ORDER BY CreatedDate DESC LIMIT 6" | head -c 1500)"
