#!/usr/bin/env bash
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .result then [.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR " + (.message|tostring|.[0:150])) end'; }
A=02ii8000000FNAnAAO
echo "ASSET $(q "SELECT Name, CreatedDate, LifecycleStartDate, LifecycleEndDate, CurrentQuantity FROM Asset WHERE Id='$A'")"
OI=$(q "SELECT ReferenceEntityItemId FROM AssetActionSource WHERE AssetAction.AssetId='$A' LIMIT 1" | jq -r '.[0].ReferenceEntityItemId // empty')
echo "ORDER ITEM $(q "SELECT Order.OrderNumber, ServiceDate, EndDate, ProductSellingModel.Name, BillingFrequency2, CreatedDate FROM OrderItem WHERE Id='$OI'")"
echo "OIRCE $(q "SELECT RateCardEntryId, CreatedDate FROM OrderItemRateCardEntry WHERE OrderItemId='$OI'")"
echo "ARCE $(q "SELECT AssetId, Name, RateCardEntryId, CreatedDate, CreatedBy.Name FROM AssetRateCardEntry WHERE AssetId IN ('$A','02ii8000000F7xFAAS','02ii8000000F8WjAAK')")"
echo "UEA $(q "SELECT Name, BillingPeriodStartDateTime, BillingPeriodEndDateTime, BillingPeriodTerm, BillingPeriodUnit, EffectiveStartDateTime, EffectiveEndDateTime FROM UsageEntitlementAccount WHERE GrantBindingTargetId='$A'")"
echo "US $(q "SELECT Name, Status, StartDateTime, EndDateTime, ConsumptionUnits FROM UsageSummary WHERE AssetId='$A'")"
echo "URS $(q "SELECT Name, Status, StartDateTime, EndDateTime, RatingDecisionDateTime FROM UsageRatableSummary WHERE AssetId='$A'")"
echo "UBPI $(q "SELECT UsageBillingPeriodItemNum, Status, StartDateTime, EndDateTime FROM UsageBillingPeriodItem WHERE AssetId='$A'")"
echo "BUCKETS $(q "SELECT Name, BucketBalance, TotalConsumedEntitlement, StartDateTime, EndDateTime FROM UsageEntitlementBucket WHERE TransactionUsageEntitlement.AssetId='$A'" 2>&1 | head -c 800)"
