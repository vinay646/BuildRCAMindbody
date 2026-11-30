#!/usr/bin/env bash
# Read-only: which objects reference Billing Arrangement, and the existing records
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)]'; }
for o in Order OrderItem Quote QuoteLineItem Asset BillingSchedule BillingScheduleGroup Invoice InvoiceLine Account BillingAccount Contract OrderAction AssetAction; do
  f=$(sf sobject describe --sobject $o --target-org target --json 2>/dev/null | jq -c '[.result.fields[]? | select((.referenceTo|index("BillingArrangement")) or (.name|test("Arrangement";"i"))) | [.name,.type,.updateable]]')
  [ "$f" != "[]" ] && echo "$o $f"
done
echo "ARR $(q "SELECT Id, Name, Status, RemainderBillingPercentage, ShouldBillRemainderToAccount, VersionNumber, CreatedDate FROM BillingArrangement")"
echo "LINES $(q "SELECT BillingArrangementId, Account.Name, BillingAccount.Name, BillingPercentage, ShouldBillRemainder FROM BillingArrangementLine")"
echo "BA $(q "SELECT Id, Name, AccountId FROM BillingAccount LIMIT 5")"
echo "ACTIONS $(sf api request rest "$API/actions/standard" --target-org target 2>/dev/null | jq -c '[.actions[]?.name | select(test("arrange|billingAcc|split";"i"))]')"
