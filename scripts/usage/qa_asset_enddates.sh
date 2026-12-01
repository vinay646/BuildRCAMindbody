#!/usr/bin/env bash
# Read-only: assets by product family, with or without an end date and a renewal term
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)]'; }
echo "WITH END DATE $(q "SELECT Product2.Family fam, COUNT(Id) n FROM Asset WHERE LifecycleEndDate != null GROUP BY Product2.Family")"
echo "NO END DATE $(q "SELECT Product2.Family fam, COUNT(Id) n FROM Asset WHERE LifecycleEndDate = null GROUP BY Product2.Family")"
echo "END DATE, NO TERM $(q "SELECT Product2.ProductCode code, COUNT(Id) n FROM Asset WHERE LifecycleEndDate != null AND RenewalTerm = null GROUP BY Product2.ProductCode")"
