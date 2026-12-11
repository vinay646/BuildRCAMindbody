#!/usr/bin/env bash
# CHANGES QA: activate order 00000358 (Usage Backdated Test): Billing Account = the self-pay account, then Activated
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1; }
ACC=001i800000DHej7AAD; OID=801i800000DHPtnAAH
sf data update record --sobject Order --record-id $OID --values "Billing_Account__c=$ACC" --target-org target --json | jq -c '{status, message}'
sf data update record --sobject Order --record-id $OID --values "Status=Activated" --target-org target --json | jq -c '{status, message}'
sleep 90
echo "ORDER $(q "SELECT OrderNumber, Status, EffectiveDate FROM Order WHERE Id='$OID'")"
echo "OIRCE $(q "SELECT RateCardEntryId, CreatedDate FROM OrderItemRateCardEntry WHERE OrderItem.OrderId='$OID'")"
echo "ASSETS $(q "SELECT Id, Name, LifecycleStartDate, LifecycleEndDate FROM Asset WHERE AccountId='$ACC'")"
echo "ARCE $(q "SELECT Name, AssetId, RateCardEntryId FROM AssetRateCardEntry WHERE Asset.AccountId='$ACC'")"
echo "BINDINGS $(q "SELECT UsageResource.Code, UsageAggregationPolicy.Name, RatingFrequencyPolicy.Name, UsageOveragePolicy.Name FROM BindingObjUsageRsrcPlcy WHERE BindingObjectId IN (SELECT Id FROM Asset WHERE AccountId='$ACC')")"
echo "UEA $(q "SELECT Id, Name, BillingPeriodStartDateTime, BillingPeriodEndDateTime FROM UsageEntitlementAccount WHERE AccountId='$ACC'")"
echo "BS $(q "SELECT BillingScheduleNumber, BillingMethod, Status, BillingScheduleStartDate FROM BillingSchedule WHERE ReferenceEntityId='$OID'")"
for f in EntlRfsh CreaUseSum UseRateSum LiabSum runtime_industries_usage__CreaUseSum; do echo "FLOW $f $(rest GET /actions/custom/flow/$f | tr -d '\n' | head -c 400)"; done
