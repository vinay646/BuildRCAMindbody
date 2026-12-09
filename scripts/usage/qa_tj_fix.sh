#!/usr/bin/env bash
# QA fix: add the missing Asset Rate Card Entry on usage assets activated before the rate card existed,
# then run Create Usage Summary and report journals, entitlement periods and failures.
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
RC=1CIi80000001DHlGAM; USD=0hEi80000001TEeEAM
# asset | rate card entry | usage resource | start date
for row in \
 "02ii8000000BrtpAAC|1CJi80000001R4bGAE|1BRi80000001HDJGA2|2026-11-29T00:00:00Z" \
 "02ii8000000BvRBAA0|1CJi80000001R4bGAE|1BRi80000001HDJGA2|2026-11-29T00:00:00Z" \
 "02ii8000000BvW1AAK|1CJi80000001R4bGAE|1BRi80000001HDJGA2|2026-11-29T00:00:00Z" \
 "02ii8000000CsCkAAK|1CJi80000001SiEGAU|1BRi80000001HA5GAM|2026-12-02T00:00:00Z"; do
  IFS='|' read -r A E U S <<< "$row"
  n=$(q "SELECT COUNT(Id) n FROM AssetRateCardEntry WHERE AssetId='$A'" | jq -r '.[0].n')
  if [ "$n" != "0" ]; then echo "asset $A already has $n"; continue; fi
  sf data create record --sobject AssetRateCardEntry --values "AssetId=$A RateCardEntryId=$E RateCardId=$RC UsageResourceId=$U RateUnitOfMeasureId=$USD StartDate=$S BindingObjectRateOrder=1" --target-org target --json | jq -c "{asset: \"$A\", status, id: .result.id, message}"
done
echo "ARCE NOW $(q "SELECT AssetId, Name FROM AssetRateCardEntry" | jq -c 'length')"
[ "${DEPLOY_PATH#*:}" = "nodpe" ] && exit 0
echo "== Create Usage Summary"
sf api request rest "$API/actions/custom/dataProcessingEngineAction/Create_Usage_Summary_v4" --method POST --body '{"inputs":[{}]}' --target-org target 2>&1 | head -c 800; echo
sleep 300
echo "JOB PARTS $(q "SELECT CreatedDate, Name, Status, InputRecordCount, OutputRecordCount, FailedRecordCount FROM BatchJobPart WHERE CreatedDate = TODAY ORDER BY CreatedDate DESC LIMIT 12" | jq -c '[.[] | [.CreatedDate[11:19], .Name, .Status, .InputRecordCount, .OutputRecordCount, .FailedRecordCount]]')"
echo "NEW FAILURES $(q "SELECT CreatedDate, Record, ErrorDescription FROM BatchJobPartFailedRecord WHERE CreatedDate = LAST_N_DAYS:1 ORDER BY CreatedDate DESC LIMIT 5")"
echo "UEA $(q "SELECT Name, BillingPeriodStartDateTime, BillingPeriodEndDateTime FROM UsageEntitlementAccount" | jq -c '[.[] | [.Name, .BillingPeriodStartDateTime, .BillingPeriodEndDateTime]]')"
echo "TJ $(q "SELECT Name, Status, Quantity FROM TransactionJournal WHERE UsageType='UsageManagement'")"
echo "SUMMARIES $(q "SELECT Name, Asset.Name, Status, ConsumptionUnits, StartDateTime, EndDateTime FROM UsageSummary ORDER BY CreatedDate DESC LIMIT 10")"
