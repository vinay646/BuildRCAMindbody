#!/usr/bin/env bash
# Read-only: full usage chain for one account (ACC in DEPLOY_PATH after ':' or default)
ACC=${DEPLOY_PATH#*:}; [ "$ACC" = "$DEPLOY_PATH" ] && ACC=001i800000D2HgQAAV
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
clean='[.[] | with_entries(select(.value != null and (.key|test("LastModified|System|IsDeleted|CreatedById|OwnerId|LastViewed|LastReferenced|attributes")|not)))]'
echo "ACCOUNT $(q "SELECT Name, CurrencyIsoCode, MB_Region__c, BillingCountry, Payer_Type__c FROM Account WHERE Id='$ACC'")"
echo "ORDERS $(q "SELECT OrderNumber, Status, CurrencyIsoCode, Billing_Account__c, ActivatedDate FROM Order WHERE AccountId='$ACC'")"
echo "ASSETS $(q "SELECT Id, Name, Product2.ProductCode, CurrencyIsoCode, LifecycleStartDate, LifecycleEndDate, CurrentQuantity FROM Asset WHERE AccountId='$ACC'")"
IDS=$(q "SELECT Id FROM Asset WHERE AccountId='$ACC'" | jq -r '[.[].Id | "'"+.+"'"] | join(",")'); [ -z "$IDS" ] && IDS="'x'"
echo "BINDINGS $(q "SELECT BindingObjectId, UsageResource.Code, UsageAggregationPolicy.Name, RatingFrequencyPolicy.Name, UsageOveragePolicy.Name FROM BindingObjUsageRsrcPlcy WHERE BindingObjectId IN ($IDS)")"
echo "ARCE $(q "SELECT Name, AssetId, RateCardEntryId, RateCardEntry.Rate, RateCardEntry.RateCard.Name, RateUnitOfMeasure.Name, NegotiatedRate, StartDate, EndDate FROM AssetRateCardEntry WHERE AssetId IN ($IDS)")"
echo "UEA $(q "SELECT Id, Name, GrantBindingTargetId, BillingPeriodStartDateTime, BillingPeriodEndDateTime FROM UsageEntitlementAccount WHERE AccountId='$ACC'")"
echo "BUCKETS $(q "SELECT Name, UsageResource.Code, BucketBalance, TotalConsumedEntitlement FROM UsageEntitlementBucket WHERE TransactionUsageEntitlement.AccountId='$ACC'")"
echo "TJ $(q "SELECT Name, Status, UsageType, Quantity, QuantityUnitOfMeasure.Name, UsageResource.Code, ReferenceRecordId, ActivityDate, CreatedDate FROM TransactionJournal WHERE AccountId='$ACC' ORDER BY CreatedDate DESC LIMIT 20")"
echo "SUMMARIES $(q "SELECT FIELDS(STANDARD) FROM UsageSummary WHERE AssetId IN ($IDS) LIMIT 20" | jq -c "$clean")"
echo "RATABLE $(q "SELECT FIELDS(STANDARD) FROM UsageRatableSummary WHERE AccountId='$ACC' LIMIT 20" | jq -c "$clean")"
echo "BPI $(q "SELECT FIELDS(STANDARD) FROM UsageBillingPeriodItem WHERE AccountId='$ACC' LIMIT 20" | jq -c "$clean")"
echo "FAILED RECS 3D $(q "SELECT CreatedDate, BatchJobPart.Name, Record, ErrorDescription FROM BatchJobPartFailedRecord WHERE CreatedDate = LAST_N_DAYS:3 ORDER BY CreatedDate DESC LIMIT 25" | jq -c '[.[] | [.CreatedDate[0:19], .BatchJobPart.Name, .Record, .ErrorDescription]]')"
echo "JOB PARTS 2D $(q "SELECT CreatedDate, Name, Status, InputRecordCount, OutputRecordCount, FailedRecordCount FROM BatchJobPart WHERE CreatedDate = LAST_N_DAYS:2 AND (NOT Name LIKE '%Writeback%') ORDER BY CreatedDate DESC LIMIT 25" | jq -c '[.[] | [.CreatedDate[0:19], .Name, .Status, .InputRecordCount, .OutputRecordCount, .FailedRecordCount]]')"
