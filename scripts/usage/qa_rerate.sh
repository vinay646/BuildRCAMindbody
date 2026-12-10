#!/usr/bin/env bash
# Re-rate the two failed Usage Ratable Summaries of account zzzzzzz with invokeRatingService
# (same context, mapping and procedure as the original rating request RR-00000013)
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
CTXID=$(sf api request rest "$API/connect/context-definitions/RateManagementContext__stdctx" --target-org target 2>/dev/null | jq -r '.contextDefinitionId // empty')
echo "CTX ID $CTXID"
for CTX in RateManagementContext__stdctx $CTXID; do
  ok=1
  for U in 1Gui80000001aW5CAI 1Gui80000001akbCAA; do
    body="{\"inputs\":[{\"recordID\":\"$U\",\"contextDefinitionID\":\"$CTX\",\"procedureName\":\"Negotiable Rating Procedure\",\"contextMappingID\":\"DefaultUsageMapping\"}]}"
    R=$(sf api request rest "$API/actions/standard/invokeRatingService" --method POST --body "$body" --target-org target 2>&1)
    echo "CALL $U ctx=$CTX => $(echo "$R" | tr -d '\n' | head -c 900)"
    echo "$R" | grep -q '"isSuccess" *: *true' || ok=0
  done
  [ $ok = 1 ] && break
done
sleep 60
echo "RATABLE $(q "SELECT Name, Status, OverageQuantity, NetUnitRate, TotalAmount, ErrorDescription, LastModifiedDate FROM UsageRatableSummary WHERE AccountId='001i800000D2HgQAAV'")"
echo "BPI $(q "SELECT UsageBillingPeriodItemNum, Status, TotalUsedQuantity, OverageQuantity, OverageAmount FROM UsageBillingPeriodItem WHERE AccountId='001i800000D2HgQAAV'")"
