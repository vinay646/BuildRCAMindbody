#!/usr/bin/env bash
# Read-only: phase 5 results
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "ORCH $(q "SELECT Name, SourceIdentifier, State, CreatedDate FROM FulfillmentPlan WHERE UsageType = 'Billing' ORDER BY CreatedDate DESC LIMIT 4")"
echo "COUNT $(q "SELECT COUNT(Id) c FROM FulfillmentPlan WHERE UsageType = 'Billing'")"
echo "FALLOUT $(q "SELECT What.Name, Owner.Name, Description, CreatedDate FROM Task WHERE Subject = 'Dunning orchestration did not start'")"
echo "STEPS $(q "SELECT Name, State, FulfillmentPlan.SourceIdentifier FROM FulfillmentStep WHERE FulfillmentPlan.SourceIdentifier = '1Eui80000000llJCAQ'" | head -c 1500)"
