#!/usr/bin/env bash
# QA fixes: (1) Term Monthly usage policy for MB_PAY_TXN; (2) fill the blank MB_PAY_TXN binding policies on the Adidas assets;
# (3) link the Payments and Marketplace rate cards to the same price books as the SMS rate card; (4) refresh the price book rate card table;
# (5) run Create Usage Summary (triggers Create Empty Summaries) and report.
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1 | tr -d '\n' | head -c 400; }
TERM=0jPi80000000nIVEAY; AGG=1cfi80000000L65AAE; RAT=1HJi80000000IszGAE; OVR=7Uki80000000IubCAE
echo "== 1"
n=$(q "SELECT COUNT(Id) n FROM ProductUsageResourcePolicy WHERE ProductUsageResourceId='1Tri80000001Qq5CAE' AND ProductSellingModelId='$TERM'" | jq -r '.[0].n')
[ "$n" = "0" ] && echo "PURP $(rest POST /sobjects/ProductUsageResourcePolicy "{\"ProductUsageResourceId\":\"1Tri80000001Qq5CAE\",\"ProductSellingModelId\":\"$TERM\",\"UsageAggregationPolicyId\":\"$AGG\",\"RatingFrequencyPolicyId\":\"$RAT\",\"UsageOveragePolicyId\":\"$OVR\"}")"
echo "== 2"
for id in $(q "SELECT Id FROM BindingObjUsageRsrcPlcy WHERE BindingObjectId IN ('02ii8000000Ey4NAAS','02ii8000000EyE2AAK') AND UsageAggregationPolicyId = null" | jq -r '.[].Id'); do
  echo "BIND $id $(rest PATCH /sobjects/BindingObjUsageRsrcPlcy/$id "{\"UsageAggregationPolicyId\":\"$AGG\",\"RatingFrequencyPolicyId\":\"$RAT\",\"UsageOveragePolicyId\":\"$OVR\"}") ok"
done
echo "== 3"
for rc in 1CIi80000001X0LGAU 1CIi80000001X0MGAU; do
  for pb in $(q "SELECT PriceBookId FROM PriceBookRateCard WHERE RateCardId='1CIi80000001DHlGAM'" | jq -r '.[].PriceBookId'); do
    have=$(q "SELECT COUNT(Id) n FROM PriceBookRateCard WHERE RateCardId='$rc' AND PriceBookId='$pb'" | jq -r '.[0].n')
    [ "$have" = "0" ] && echo "PBRC $rc $pb $(rest POST /sobjects/PriceBookRateCard "{\"PriceBookId\":\"$pb\",\"RateCardId\":\"$rc\",\"RateCardType\":\"Base\"}")"
  done
done
echo "PBRC NOW $(q "SELECT PriceBook.Name, RateCard.Name FROM PriceBookRateCard WHERE RateCard.Name LIKE 'Mindbody%'" | jq -c '[.[] | [.PriceBook.Name, .RateCard.Name]]')"
echo "== 4"
n=$(sf api request rest "$API/actions/standard/refreshDecisionTable" --target-org target 2>/dev/null | jq -r '.inputs[0].name')
for dn in Pricebook_Rate_Card_Decision_Table Rate_Card_Entries_2 Rate_Card_Entry_Resolution_Entries_2; do
  id=$(q "SELECT Id FROM DecisionTable WHERE DeveloperName='$dn'" | jq -r '.[0].Id'); v=$id; echo "$n" | grep -qi name && v=$dn
  echo "REFRESH $dn $(rest POST /actions/standard/refreshDecisionTable "{\"inputs\":[{\"$n\":\"$v\"}]}" | grep -o '"isSuccess" *: *[a-z]*')"
done
echo "== 5"
rest POST /actions/custom/dataProcessingEngineAction/Create_Usage_Summary_v4 '{"inputs":[{}]}'; echo
sleep 240
echo "CES PARTS $(q "SELECT CreatedDate, Name, Status, InputRecordCount, OutputRecordCount, FailedRecordCount FROM BatchJobPart WHERE CreatedDate = TODAY AND Name LIKE 'Create Empty%' ORDER BY CreatedDate DESC LIMIT 3" | jq -c '[.[] | [.CreatedDate[11:19], .Status, .InputRecordCount, .OutputRecordCount, .FailedRecordCount]]')"
echo "CES FAILED NEW $(q "SELECT CreatedDate, Record, ErrorDescription FROM BatchJobPartFailedRecord WHERE CreatedDate = TODAY ORDER BY CreatedDate DESC LIMIT 3" | jq -c '[.[] | [.CreatedDate[11:19], .Record, .ErrorDescription]]')"
echo "UEA 1970 $(q "SELECT Name, Account.Name FROM UsageEntitlementAccount WHERE BillingPeriodStartDateTime < 2000-01-01T00:00:00Z" | jq -c '[.[] | [.Name, .Account.Name]]')"
