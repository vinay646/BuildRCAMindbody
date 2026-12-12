#!/usr/bin/env bash
# Read-only: quote/order line group objects and fields; how groups carry to orders and assets
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .result then [.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR " + (.message|tostring|.[0:160])) end'; }
d() { sf api request rest "$API/sobjects/$1/describe" --target-org target 2>/dev/null | jq -c '[.fields[] | {n:.name, t:.type, r:(.referenceTo|join(","))}] | map(select(.n|test("^(Id|IsDeleted|CreatedDate|CreatedById|LastModifiedDate|LastModifiedById|SystemModstamp|LastViewedDate|LastReferencedDate|CurrencyIsoCode)$")|not))' 2>/dev/null || echo "not found"; }
for o in QuoteLineGroup OrderItemGroup QuoteLineItem OrderItem Asset BillingSchedule InvoiceLine; do echo "OBJ $o $(d $o | head -c 2500)"; done
echo "QLG SAMPLE $(q "SELECT FIELDS(STANDARD) FROM QuoteLineGroup ORDER BY CreatedDate DESC LIMIT 3")"
echo "OIG COUNT $(sf data query --query "SELECT COUNT() FROM OrderItemGroup" --target-org target --json 2>&1 | jq -r '.result.totalSize // .message')"
