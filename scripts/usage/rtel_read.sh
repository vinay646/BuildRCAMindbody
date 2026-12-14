#!/usr/bin/env bash
# READ ONLY: error logs on the test quotes
F=$(sf sobject describe --sobject RevenueTransactionErrorLog --target-org target --json | jq -r '[.result.fields[] | select(.type!="address") | .name] | join(",")')
for Q in 0Q0i8000000CNiPCAW 0Q0i8000000CNQfCAO 0Q0i8000000CNGzCAO; do
  echo "RTEL $Q $(sf data query --query "SELECT $F FROM RevenueTransactionErrorLog WHERE PrimaryRecordId='$Q' OR RelatedRecordId='$Q'" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | with_entries(select(.value != null))] // .message' | head -c 2500)"
done
