#!/usr/bin/env bash
# Reset the two RatingFailed ratable summaries of account zzzzzzz so the standard Liable Summary job rates them again
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
echo "UPDATEABLE $(sf api request rest "$API/sobjects/UsageRatableSummary/describe" --target-org target 2>/dev/null | jq -c '[.fields[] | select(.updateable) | .name]')"
for U in 1Gui80000001aW5CAI 1Gui80000001akbCAA; do
  for S in SummaryCreated New; do
    R=$(sf data update record --sobject UsageRatableSummary --record-id $U --values "Status=$S" --target-org target --json 2>&1 | jq -c '{status, message}')
    echo "SET $U $S => $R"; echo "$R" | grep -q '"status":0' && break
  done
done
sf api request rest "$API/actions/custom/dataProcessingEngineAction/Create_Liable_Summary_v4" --method POST --body '{"inputs":[{}]}' --target-org target 2>&1 | jq -c '[.[]? | {isSuccess, outputValues, errors}]'
sleep 240
echo "RATABLE $(q "SELECT Name, Status, OverageQuantity, NetUnitRate, TotalAmount, ErrorDescription, LastModifiedDate FROM UsageRatableSummary WHERE AccountId='001i800000D2HgQAAV'")"
echo "BPI $(q "SELECT UsageBillingPeriodItemNum, Status, TotalUsedQuantity, OverageQuantity, OverageAmount FROM UsageBillingPeriodItem WHERE AccountId='001i800000D2HgQAAV'")"
echo "RR $(q "SELECT Name, Status, CreatedDate FROM RatingRequest ORDER BY CreatedDate DESC LIMIT 3")"
