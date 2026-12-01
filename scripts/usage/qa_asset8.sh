#!/usr/bin/env bash
# Read-only: renewal fields on the bundle assets of the Accelerate x 8 assets
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end)'; }
for acc in "Cloud Distributors" "SFS Test Region Account"; do
echo "$acc $(q "SELECT Name, CurrentQuantity, LifecycleStartDate, RenewalTerm, RenewalTermUnit FROM Asset WHERE Account.Name = '$acc' AND CurrentQuantity = 8 ORDER BY LifecycleStartDate, Name" | jq -c '[.[] | [.Name[0:22], .LifecycleStartDate[0:10], .RenewalTerm, .RenewalTermUnit]]')"
done
