#!/usr/bin/env bash
# QA fix for account zzzzzzz (001i800000D2HgQAAV): add the missing Asset Rate Card Entry (active SMS rate 1CJi80000001UgnGAE)
# on the two SMS overage assets, then run Create Liable Summary and report the ratable summaries.
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
ACC=001i800000D2HgQAAV; RCE=1CJi80000001UgnGAE
echo "ARCE ON ACCOUNT BEFORE $(q "SELECT Name, AssetId, RateCardEntryId, StartDate FROM AssetRateCardEntry WHERE Asset.AccountId='$ACC'")"
echo "QLRCE COUNT (whole org) $(q "SELECT COUNT(Id) n FROM QuoteLineRateCardEntry") OIRCE $(q "SELECT COUNT(Id) n FROM OrderItemRateCardEntry")"
for row in "02ii8000000EdeDAAS|2026-12-09T00:00:00Z" "02ii8000000EuVNAA0|2026-12-10T00:00:00Z"; do
  A=${row%|*}; S=${row#*|}
  n=$(q "SELECT COUNT(Id) n FROM AssetRateCardEntry WHERE AssetId='$A'" | jq -r '.[0].n')
  if [ "$n" != "0" ]; then echo "asset $A already has $n"; continue; fi
  sf data create record --sobject AssetRateCardEntry --values "AssetId=$A RateCardEntryId=$RCE StartDate=$S BindingObjectRateOrder=1" --target-org target --json | jq -c "{asset: \"$A\", status, id: .result.id, message}"
done
echo "ARCE ON ACCOUNT AFTER $(q "SELECT Name, AssetId, RateCardEntryId, RateUnitOfMeasure.Name, StartDate FROM AssetRateCardEntry WHERE Asset.AccountId='$ACC'")"
echo "== Create Liable Summary"
sf api request rest "$API/actions/custom/dataProcessingEngineAction/Create_Liable_Summary_v4" --method POST --body '{"inputs":[{}]}' --target-org target 2>&1 | jq -c '[.[]? | {isSuccess, outputValues, errors}]' 2>/dev/null || true
sleep 240
echo "RATABLE $(q "SELECT Name, AssetId, Status, OverageQuantity, NetUnitRate, TotalAmount, ErrorDescription, LastModifiedDate FROM UsageRatableSummary WHERE AccountId='$ACC'")"
echo "BPI $(q "SELECT UsageBillingPeriodItemNum, AssetId, Status, TotalUsedQuantity, OverageQuantity, OverageAmount FROM UsageBillingPeriodItem WHERE AccountId='$ACC'")"
echo "JOB PARTS $(q "SELECT CreatedDate, Name, Status, InputRecordCount, OutputRecordCount, FailedRecordCount FROM BatchJobPart WHERE CreatedDate = TODAY AND (NOT Name LIKE '%Writeback%') ORDER BY CreatedDate DESC LIMIT 12" | jq -c '[.[] | [.CreatedDate[11:19], .Name, .Status, .InputRecordCount, .OutputRecordCount, .FailedRecordCount]]')"
echo "FAILED $(q "SELECT CreatedDate, BatchJobPart.Name, Record, ErrorDescription FROM BatchJobPartFailedRecord WHERE CreatedDate = TODAY ORDER BY CreatedDate DESC LIMIT 5")"
