#!/usr/bin/env bash
# CHANGES QA: entitlement refresh, empty summaries, October usage (1,500 SMS), then the usage chain x4 for test asset FUXG
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1; }
ACC=001i800000DHej7AAD; A=02ii8000000FUXGAA4; UR=1BRi80000001HDJGA2; UOM=0hEi80000001lPtEAI
NS=runtime_industries_usage__
run() { echo "RUN $1 $(rest POST /actions/custom/flow/$NS$1 '{"inputs":[{}]}' | tr -d '\n' | jq -c '[.[]? | {isSuccess, errors}]' 2>/dev/null | head -c 300)"; }
waitjobs() { for i in $(seq 1 30); do n=$(sf data query --query "SELECT COUNT() FROM BatchJob WHERE CreatedDate = TODAY AND Status NOT IN ('Completed','Failed','CompletedWithFailures','Canceled')" --target-org target --json 2>/dev/null | jq -r '.result.totalSize // 0'); [ "$n" = "0" ] && break; sleep 10; done; sleep 15; }
state() {
  echo "  UEA $(q "SELECT Name, BillingPeriodStartDateTime, BillingPeriodEndDateTime FROM UsageEntitlementAccount WHERE GrantBindingTargetId='$A'" | jq -c '[.[] | [.Name, .BillingPeriodStartDateTime[0:10], .BillingPeriodEndDateTime[0:10]]]')"
  echo "  TJ $(q "SELECT Name, Quantity, Status FROM TransactionJournal WHERE ReferenceRecordId='$A'" | jq -c '[.[] | [.Name, .Quantity, .Status]]')"
  echo "  US $(q "SELECT Name, Status, ConsumptionUnits, StartDateTime, EndDateTime FROM UsageSummary WHERE AssetId='$A' ORDER BY StartDateTime" | jq -c '[.[] | [.Name, .Status, .ConsumptionUnits, .StartDateTime[0:10], .EndDateTime[0:10]]]')"
  echo "  URS $(q "SELECT Name, Status, OverageQuantity, NetUnitRate, TotalAmount, StartDateTime, ErrorDescription FROM UsageRatableSummary WHERE AssetId='$A' ORDER BY StartDateTime" | jq -c '[.[] | [.Name, .Status, .OverageQuantity, .NetUnitRate, .TotalAmount, .StartDateTime[0:10], .ErrorDescription]]')"
  echo "  LIABLE $(q "SELECT UsageBillingPeriodItemNum, Status, TotalUsedQuantity, OverageQuantity, OverageAmount, StartDateTime, EndDateTime FROM UsageBillingPeriodItem WHERE AssetId='$A' ORDER BY StartDateTime" | jq -c '[.[] | [.UsageBillingPeriodItemNum, .Status, .TotalUsedQuantity, .OverageQuantity, .OverageAmount, .StartDateTime[0:10], .EndDateTime[0:10]]]')"
}
echo "===== 1. entitlement refresh (backdated order)"; echo "INPUTS EntlRfsh $(rest GET /actions/custom/flow/${NS}EntlRfsh | jq -c '[.inputs[]? | {name,type,required}]' 2>/dev/null)"; run EntlRfsh; waitjobs
echo "===== 2. empty summaries"; run CreaUseSum; waitjobs; state
echo "===== 3. October usage"
sf data create record --sobject TransactionJournal --values "AccountId=$ACC ReferenceRecordId=$A UsageResourceId=$UR QuantityUnitOfMeasureId=$UOM Quantity=1500 UsageType=UsageManagement Status=Pending ActivityDate=2026-10-15T12:00:00Z StartDate=2026-10-15T12:00:00Z EndDate=2026-10-15T12:00:00Z" --target-org target --json | jq -c '{status, id: .result.id, message}'
for p in 1 2 3 4; do
  echo "===== pass $p"; run CreaUseSum; waitjobs; run UseRateSum; waitjobs; run LiabSum; waitjobs; state
done
