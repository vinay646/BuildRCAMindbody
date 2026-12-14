#!/usr/bin/env bash
# CHANGES QA (test order 00000394): trace the running user, complete the activation task on order 00000394, print the errors
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
U=$(sf org display user --target-org target --json | jq -r '.result.id')
DL=$(sf data query --use-tooling-api --query "SELECT Id FROM DebugLevel WHERE DeveloperName = 'MB_Coupon_Debug'" --target-org target --json | jq -r '.result.records[0].Id // empty')
for id in $(sf data query --use-tooling-api --query "SELECT Id FROM TraceFlag WHERE TracedEntityId = '$U'" --target-org target --json | jq -r '.result.records[]?.Id'); do sf data delete record --use-tooling-api --sobject TraceFlag --record-id "$id" --target-org target >/dev/null; done
S=$(date -u +%Y-%m-%dT%H:%M:%SZ); E=$(date -u -d '+1 hours' +%Y-%m-%dT%H:%M:%SZ)
sf data create record --use-tooling-api --sobject TraceFlag --values "TracedEntityId=$U DebugLevelId=$DL LogType=USER_DEBUG StartDate=$S ExpirationDate=$E" --target-org target --json >/dev/null
T=$(q "SELECT Id FROM Task WHERE What.Name='00000394' AND Subject='Order Activation Failed - Action Required' LIMIT 1" | jq -r '.[0].Id')
echo "COMPLETE $(sf api request rest "$API/sobjects/Task/$T" --method PATCH --body '{"Status":"Completed"}' --target-org target 2>&1 | tr -d '\n' | head -c 1500)"
sleep 20
for id in $(sf data query --use-tooling-api --query "SELECT Id FROM ApexLog WHERE StartTime >= $S ORDER BY StartTime" --target-org target --json | jq -r '.result.records[].Id'); do
  sf api request rest "$API/tooling/sobjects/ApexLog/$id/Body" --target-org target 2>/dev/null | grep -E "FLOW_ELEMENT_ERROR|FLOW_ELEMENT_FAULT|FATAL_ERROR|EXCEPTION_THROWN|VALIDATION_FAIL|FLOW_START_INTERVIEW_BEGIN|FLOW_ELEMENT_BEGIN.*(Activate|Contract|Update_Order|Check_)" | sed -E 's/^[0-9:.]+ \([0-9]+\)\|//' | grep -v "MB QLI Location" | cut -c1-700 | head -40 | sed 's/^/LOG /'
done
echo "ORDER $(q "SELECT OrderNumber, Status, ContractId FROM Order WHERE OrderNumber='00000394'")"
echo "TASK $(q "SELECT Status, Description FROM Task WHERE Id='$T'")"
