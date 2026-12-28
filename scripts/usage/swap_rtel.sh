#!/usr/bin/env bash
# READ ONLY
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[] | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR: " + .message) end'; }
F=$(sf sobject describe --sobject RevenueTransactionErrorLog --target-org target --json | jq -r '[.result.fields[] | select(.type!="address" and .type!="location") | .name] | join(",")')
echo "RTEL FIELDS $F"
echo "RTEL $(q "SELECT $F FROM RevenueTransactionErrorLog WHERE CreatedDate = LAST_N_DAYS:2 ORDER BY CreatedDate DESC LIMIT 6" | head -c 6000)"
echo "QUOTES TODAY NO ACCOUNT $(q "SELECT QuoteNumber, Name, Status, CalculationStatus, CreatedBy.Name, CreatedDate, (SELECT Product2.ProductCode, Quantity, EndDate, SubscriptionTerm FROM QuoteLineItems) FROM Quote WHERE CreatedDate = LAST_N_DAYS:3 AND AccountId = null ORDER BY CreatedDate DESC LIMIT 10" | head -c 5000)"
