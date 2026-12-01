#!/usr/bin/env bash
# Read-only: Accelerate assets with quantity 8 and their renewal fields
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end)'; }
echo "ASSETS $(q "SELECT Id, Name, Account.Name, CurrentQuantity, LifecycleStartDate, LifecycleEndDate, RenewalTerm, RenewalTermUnit, UnitPriceUplift, LastModifiedDate FROM Asset WHERE Product2.ProductCode = 'MB-ACC' AND CurrentQuantity = 8")"
