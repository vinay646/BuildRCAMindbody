#!/usr/bin/env bash
# Re-rate the two failed Usage Ratable Summaries of account zzzzzzz with the standard invokeRatingService action
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
D=$(sf api request rest "$API/actions/standard/invokeRatingService" --target-org target 2>/dev/null)
echo "INPUTS $(echo "$D" | jq -c '[.inputs[]? | {name, type, required, description}]')"
URS='["1Gui80000001aW5CAI","1Gui80000001akbCAA"]'
for name in $(echo "$D" | jq -r '.inputs[]? | select(.type|test("ID|STRING|SOBJECT|reference";"i")) | .name' | head -3); do
  for body in "{\"inputs\":[{\"$name\":$URS}]}" "{\"inputs\":[{\"$name\":\"1Gui80000001aW5CAI\"},{\"$name\":\"1Gui80000001akbCAA\"}]}"; do
    R=$(sf api request rest "$API/actions/standard/invokeRatingService" --method POST --body "$body" --target-org target 2>&1)
    echo "TRY $name $(echo "$body" | head -c 120) => $(echo "$R" | head -c 700)"
    echo "$R" | grep -q '"isSuccess" *: *true' && break 2
  done
done
sleep 90
echo "RATABLE $(q "SELECT Name, Status, OverageQuantity, NetUnitRate, TotalAmount, ErrorDescription, LastModifiedDate FROM UsageRatableSummary WHERE AccountId='001i800000D2HgQAAV'")"
echo "BPI $(q "SELECT UsageBillingPeriodItemNum, Status, TotalUsedQuantity, OverageQuantity, OverageAmount FROM UsageBillingPeriodItem WHERE AccountId='001i800000D2HgQAAV'")"
