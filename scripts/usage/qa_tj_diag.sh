#!/usr/bin/env bash
# Read-only: why Transaction Journals are not processed by Create Usage Summary (QA)
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
echo "TJ BY STATUS $(q "SELECT Status, UsageType, COUNT(Id) n FROM TransactionJournal GROUP BY Status, UsageType")"
echo "PENDING TJ $(q "SELECT Name, Account.Name, ReferenceRecordId, ReferenceRecord.Name, UsageResource.Code, Quantity, QuantityUnitOfMeasure.Name, ActivityDate, StartDate, EndDate, CreatedDate FROM TransactionJournal WHERE Status != 'Processed' ORDER BY CreatedDate DESC LIMIT 15")"
echo "PRODUCT USAGE RESOURCES WITHOUT POLICY $(q "SELECT Product.ProductCode, UsageResource.Code, Status, (SELECT Id, UsageAggregationPolicyId, RatingFrequencyPolicyId, UsageOveragePolicyId, ProductSellingModelId FROM ProductUsageResourcePolicies) FROM ProductUsageResource" | jq -c '[.[] | {p: .Product.ProductCode, r: .UsageResource.Code, s: .Status, pol: (.ProductUsageResourcePolicies.records // [] | map(del(.attributes)))}]')"
echo "BINDING POLICIES WITH BLANKS $(q "SELECT Id, BindingObjectId, UsageResource.Code, UsageAggregationPolicyId, RatingFrequencyPolicyId, UsageOveragePolicyId FROM BindingObjUsageRsrcPlcy WHERE UsageAggregationPolicyId = null OR RatingFrequencyPolicyId = null OR UsageOveragePolicyId = null LIMIT 50")"
echo "BINDING POLICY COUNT $(q "SELECT COUNT(Id) n FROM BindingObjUsageRsrcPlcy")"
echo "UEA BAD PERIOD $(q "SELECT Id, Name, Account.Name, GrantBindingTargetId, BillingPeriodStartDateTime, BillingPeriodEndDateTime FROM UsageEntitlementAccount WHERE BillingPeriodStartDateTime < 2000-01-01T00:00:00Z OR BillingPeriodStartDateTime = null LIMIT 30")"
echo "UEA COUNT $(q "SELECT COUNT(Id) n FROM UsageEntitlementAccount")"
echo "BILLING POLICIES $(q "SELECT Id, Name, UsageAccumulationMethod, UsageAccumulationPeriod, Status FROM UsageResourceBillingPolicy")"
echo "RATING FREQ $(q "SELECT Id, Name FROM RatingFrequencyPolicy")"
echo "OVERAGE $(q "SELECT Id, Name FROM UsageOveragePolicy")"
echo "RECENT JOB PARTS $(q "SELECT BatchJob.Id, CreatedDate, Name, Status, InputRecordCount, OutputRecordCount, FailedRecordCount FROM BatchJobPart WHERE CreatedDate = LAST_N_DAYS:7 AND FailedRecordCount > 0 ORDER BY CreatedDate DESC LIMIT 10")"
echo "FAILED RECORDS $(q "SELECT CreatedDate, BatchJobPart.Name, ErrorCode, ErrorMessage, RecordId FROM BatchJobPartFailedRecord ORDER BY CreatedDate DESC LIMIT 10")"
