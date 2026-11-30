#!/usr/bin/env bash
# Read-only: Billing Arrangement objects, fields and records
API="/services/data/v$ORG_API"
sf api request rest "$API/sobjects" --target-org target 2>/dev/null | jq -r '.sobjects[] | select(.name|test("BillingArrangement|BillingArr|PayerArr|BillTo";"i")) | "\(.name) createable=\(.createable)"'
for o in BillingArrangement BillingArrangementLine; do
  echo "== $o"; sf sobject describe --sobject $o --target-org target --json 2>/dev/null | jq -c '[.result.fields[]? | select(.name|test("^(Id|IsDeleted|SystemModstamp|LastModifiedById|CreatedById|LastViewedDate|LastReferencedDate)$")|not) | [.name,.type,(.referenceTo|join("/")),([.picklistValues[]?.value]|join("|"))]]'
  sf data query --query "SELECT COUNT() FROM $o" --target-org target --json 2>/dev/null | jq -c '.result.totalSize // .message'
done
