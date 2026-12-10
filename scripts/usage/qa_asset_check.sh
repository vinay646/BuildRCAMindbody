#!/usr/bin/env bash
# Read-only: did asset get its usage rate automatically?
A=${A:-02ii8000000F7xFAAS}
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
echo "ASSET $(q "SELECT Name, Account.Name, AccountId, Product2.ProductCode, CreatedDate, LifecycleStartDate FROM Asset WHERE Id='$A'")"
echo "SOURCE $(q "SELECT AssetAction.Asset.Name, ReferenceEntityItemId, CreatedDate FROM AssetActionSource WHERE AssetAction.AssetId='$A' LIMIT 3")"
OI=$(q "SELECT ReferenceEntityItemId FROM AssetActionSource WHERE AssetAction.AssetId='$A' LIMIT 1" | jq -r '.[0].ReferenceEntityItemId // empty')
echo "ORDER ITEM $(q "SELECT Order.OrderNumber, Order.Status, ProductSellingModel.Name, CreatedDate FROM OrderItem WHERE Id='$OI'")"
echo "OIRCE $(q "SELECT RateCardEntryId, RateCardEntry.Rate, CreatedDate FROM OrderItemRateCardEntry WHERE OrderItemId='$OI'")"
echo "ARCE $(q "SELECT Name, RateCardEntryId, RateUnitOfMeasure.Name, CreatedDate, CreatedBy.Name FROM AssetRateCardEntry WHERE AssetId='$A'")"
echo "BINDINGS $(q "SELECT UsageResource.Code, UsageAggregationPolicy.Name, RatingFrequencyPolicy.Name, UsageOveragePolicy.Name FROM BindingObjUsageRsrcPlcy WHERE BindingObjectId='$A'")"
echo "UEA $(q "SELECT Name, BillingPeriodStartDateTime, BillingPeriodEndDateTime FROM UsageEntitlementAccount WHERE GrantBindingTargetId='$A'")"
