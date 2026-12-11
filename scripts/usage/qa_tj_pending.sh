#!/usr/bin/env bash
# Read-only: why Create Usage Summary does not pick up Pending Transaction Journals
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
echo "TJ STATUS $(q "SELECT Status, UsageType, COUNT(Id) n FROM TransactionJournal WHERE UsageType='UsageManagement' GROUP BY Status, UsageType")"
P=$(q "SELECT Id, Name, Account.Name, AccountId, ReferenceRecordId, UsageResourceId, UsageResource.Code, Quantity, QuantityUnitOfMeasure.Name, QuantityUnitOfMeasureId, ActivityDate, StartDate, EndDate, Status, CreatedDate, CreatedBy.Name FROM TransactionJournal WHERE UsageType='UsageManagement' AND Status != 'Processed' ORDER BY CreatedDate DESC LIMIT 10")
echo "PENDING $(echo "$P" | jq -c '[.[] | {n:.Name, acc:.Account.Name, ref:.ReferenceRecordId, res:.UsageResource.Code, qty:.Quantity, uom:.QuantityUnitOfMeasure.Name, act:.ActivityDate, s:.StartDate, e:.EndDate, st:.Status, created:.CreatedDate, by:.CreatedBy.Name}]')"
for row in $(echo "$P" | jq -r '.[] | "\(.ReferenceRecordId)|\(.UsageResourceId)|\(.AccountId)"' | sort -u); do
  A=${row%%|*}; R=$(echo $row | cut -d'|' -f2); AC=${row##*|}
  echo "-- ref $A"
  echo "   ASSET $(q "SELECT Name, Product2.ProductCode, AccountId, Status, LifecycleStartDate, LifecycleEndDate FROM Asset WHERE Id='$A'" | jq -c '[.[] | [.Name, .Product2.ProductCode, .AccountId, .Status, .LifecycleStartDate, .LifecycleEndDate]]')"
  echo "   UEA $(q "SELECT Name, AccountId, BillingPeriodStartDateTime, BillingPeriodEndDateTime FROM UsageEntitlementAccount WHERE GrantBindingTargetId='$A'" | jq -c '[.[] | [.Name, .AccountId, .BillingPeriodStartDateTime, .BillingPeriodEndDateTime]]')"
  echo "   BIND $(q "SELECT UsageResourceId, UsageResource.Code, UsageAggregationPolicy.Name FROM BindingObjUsageRsrcPlcy WHERE BindingObjectId='$A'" | jq -c '[.[] | [.UsageResource.Code, .UsageAggregationPolicy.Name, (.UsageResourceId == "'$R'")]]')"
  echo "   SUMMARY $(q "SELECT Name, Status, ConsumptionUnits, StartDateTime, EndDateTime FROM UsageSummary WHERE AssetId='$A'" | jq -c '[.[] | [.Name, .Status, .ConsumptionUnits, .StartDateTime, .EndDateTime]]')"
  echo "   ARCE $(q "SELECT COUNT(Id) n FROM AssetRateCardEntry WHERE AssetId='$A'")"
done
echo "JOBS TODAY $(q "SELECT CreatedDate, BatchJobId, Name, Status, InputRecordCount, OutputRecordCount, FailedRecordCount FROM BatchJobPart WHERE CreatedDate = LAST_N_DAYS:1 ORDER BY CreatedDate DESC LIMIT 25" | jq -c '[.[] | [.CreatedDate[0:19], .Name, .Status, .InputRecordCount, .OutputRecordCount, .FailedRecordCount]]')"
echo "FAILED $(q "SELECT CreatedDate, BatchJobPart.Name, Record, ErrorDescription FROM BatchJobPartFailedRecord WHERE CreatedDate = LAST_N_DAYS:1 ORDER BY CreatedDate DESC LIMIT 6" | jq -c '[.[] | [.CreatedDate[0:19], .BatchJobPart.Name, .Record, .ErrorDescription]]')"
