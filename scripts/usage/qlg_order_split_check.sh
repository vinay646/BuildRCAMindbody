#!/usr/bin/env bash
# READ ONLY: why one quote with groups split into 2 orders; createOrderFromQuote inputs; active Won/Order flows in QA
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
for Q in 0Q0i80000009q7R 0Q0i8000000Bd65CAC; do
  echo "QUOTE $Q $(q "SELECT QuoteNumber, AccountId, Account.Name, CreatedDate FROM Quote WHERE Id='$Q'")"
  echo " GROUPS $(q "SELECT Name, SortOrder, Location_Account__c FROM QuoteLineGroup WHERE QuoteId='$Q'")"
  echo " LINES $(q "SELECT Product2.ProductCode, QuoteLineGroup.Name, BillingFrequency, StartDate, LegalEntityId, BillingTreatmentId, ProductSellingModel.SellingModelType FROM QuoteLineItem WHERE QuoteId='$Q'")"
  echo " ORDERS $(q "SELECT OrderNumber, AccountId, Account.Name, Billing_Account__c, BillToContactId, Status, EffectiveDate, CreatedBy.Name, CreatedDate FROM Order WHERE QuoteId='$Q'")"
  echo " OI $(q "SELECT Order.OrderNumber, Product2.ProductCode, OrderItemGroup.Name, LegalEntityId, BillingFrequency2 FROM OrderItem WHERE Order.QuoteId='$Q'" )"
done
echo "ACTION $(sf api request rest "$API/actions/standard/createOrderFromQuote" --target-org target 2>&1 | jq -c '{inputs: [.inputs[]? | {name, type, required, description}], outputs: [.outputs[]? | .name]}')"
echo "FLOWS $(q "SELECT ApiName, IsActive, ProcessType, TriggerObjectOrEventLabel, LastModifiedBy FROM FlowDefinitionView WHERE (TriggerObjectOrEventLabel IN ('Opportunity','Order','Quote Line Group','Order Item Group') OR ApiName LIKE '%Order%') AND IsActive = true")"
echo "ORDER FIELDS $(sf sobject describe --sobject Order --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Bill|Payer|Location|Group|Account";"i")) | .name]')"
echo "QLG ACCT FIELDS $(sf sobject describe --sobject Account --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Payer|Billing_Account|Resolved";"i")) | {n:.name,t:.type,r:.referenceTo}]')"
