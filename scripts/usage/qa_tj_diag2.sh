#!/usr/bin/env bash
# Read-only: per entitlement account asset, its product, binding policies; batch job error detail
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1; }
for a in $(q "SELECT GrantBindingTargetId FROM UsageEntitlementAccount" | jq -r '.[].GrantBindingTargetId'); do
  echo "ASSET $a $(q "SELECT Name, Product2.ProductCode, Status, LifecycleStartDate, LifecycleEndDate, CurrentQuantity FROM Asset WHERE Id='$a'" | jq -c '.[0] | [.Name, .Product2.ProductCode, .Status, .LifecycleStartDate, .LifecycleEndDate, .CurrentQuantity]')"
  echo "   BINDINGS $(q "SELECT UsageResource.Code, UsageAggregationPolicy.Name, RatingFrequencyPolicy.Name, UsageOveragePolicy.Name, EffectiveStartDate, EffectiveEndDate FROM BindingObjUsageRsrcPlcy WHERE BindingObjectId='$a'" | jq -c '[.[] | [.UsageResource.Code, .UsageAggregationPolicy.Name, .RatingFrequencyPolicy.Name, .UsageOveragePolicy.Name, .EffectiveStartDate, .EffectiveEndDate]]')"
done
echo "UEA ALL $(rest GET "$API/sobjects/UsageEntitlementAccount/1Gvi80000000aBZCAY" | jq -c 'with_entries(select(.value != null and (.key|test("Created|LastModified|System|attributes")|not)))')"
echo "MB PRODUCT POLICIES $(q "SELECT ProductUsageResource.Product.ProductCode, ProductUsageResource.UsageResource.Code, ProductSellingModel.Name, UsageAggregationPolicy.Name, RatingFrequencyPolicy.Name, UsageOveragePolicy.Name FROM ProductUsageResourcePolicy WHERE ProductUsageResource.Product.ProductCode LIKE 'MB-%'" | jq -c '[.[] | [.ProductUsageResource.Product.ProductCode, .ProductUsageResource.UsageResource.Code, .ProductSellingModel.Name, .UsageAggregationPolicy.Name, .RatingFrequencyPolicy.Name, .UsageOveragePolicy.Name]]')"
echo "JOB $(rest GET "$API/sobjects/BatchJob/0mdi8000000DAnxAAG" | jq -c 'with_entries(select(.value != null and (.key|test("attributes|System|LastModified")|not)))')"
for p in $(q "SELECT Id FROM BatchJobPart WHERE BatchJobId='0mdi8000000DAnxAAG'" | jq -r '.[].Id'); do
  echo "PART $(rest GET "$API/sobjects/BatchJobPart/$p" | jq -c 'with_entries(select(.value != null and (.key|test("attributes|System|LastModified")|not)))' | head -c 2500)"
done
echo "FAILED $(q "SELECT FIELDS(STANDARD) FROM BatchJobPartFailedRecord WHERE BatchJobPart.BatchJobId='0mdi8000000DAnxAAG' LIMIT 10" | head -c 3000)"
