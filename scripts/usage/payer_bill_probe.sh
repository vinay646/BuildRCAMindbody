#!/usr/bin/env bash
# Read-only: payer fields on Account and the fields that tie billing schedules/invoices to a billing account
for o in Account BillingSchedule BillingScheduleGroup OrderItem Order Invoice Quote; do
 echo "F $o $(sf sobject describe --sobject $o --target-org target --json 2>/dev/null | jq -c '[.result.fields[] | select(.name|test("(?i)payer|billingaccount|billtocontact|BillingArrangement|Billing_Account|^AccountId$|BillToContactId")) | {n:.name, t:.type, r:(.referenceTo|join(",")), c:.calculated}]')"
done
echo "FLOWS $(ls force-app/main/default/flows | grep -i -E 'payer|bill' | tr '\n' ' ')"
echo "BSG $(sf data query --query "SELECT COUNT() FROM BillingScheduleGroup" --target-org target --json | jq .result.totalSize) BS $(sf data query --query "SELECT COUNT() FROM BillingSchedule" --target-org target --json | jq .result.totalSize)"
echo "PAYERFLOWS $(sf data query --query "SELECT ApiName, TriggerObjectOrEventLabel, IsActive FROM FlowDefinitionView WHERE ApiName LIKE '%Payer%' OR ApiName LIKE '%Billing%'" --target-org target --json | jq -c '[.result.records[]?|del(.attributes)]')"
