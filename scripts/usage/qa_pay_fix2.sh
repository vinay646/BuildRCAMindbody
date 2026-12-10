#!/usr/bin/env bash
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1 | tr -d '\n' | head -c 600; }
for rc in 1CIi80000001X0LGAU 1CIi80000001X0MGAU; do
  for pb in $(q "SELECT PriceBookId FROM PriceBookRateCard WHERE RateCardId='1CIi80000001DHlGAM'" | jq -r '.[].PriceBookId'); do
    have=$(q "SELECT COUNT(Id) n FROM PriceBookRateCard WHERE RateCardId='$rc' AND PriceBookId='$pb'" | jq -r '.[0].n')
    [ "$have" = "0" ] && echo "PBRC $rc $pb $(rest POST /sobjects/PriceBookRateCard "{\"PriceBookId\":\"$pb\",\"RateCardId\":\"$rc\"}")"
  done
done
echo "PBRC NOW $(q "SELECT PriceBook.Name, RateCard.Name FROM PriceBookRateCard WHERE RateCard.Name LIKE 'Mindbody%'" | jq -c '[.[] | [.PriceBook.Name, .RateCard.Name]]')"
n=$(sf api request rest "$API/actions/standard/refreshDecisionTable" --target-org target 2>/dev/null | jq -r '.inputs[0].name')
id=$(q "SELECT Id FROM DecisionTable WHERE DeveloperName='Pricebook_Rate_Card_Decision_Table'" | jq -r '.[0].Id'); v=$id; echo "$n" | grep -qi name && v=Pricebook_Rate_Card_Decision_Table
echo "REFRESH $(rest POST /actions/standard/refreshDecisionTable "{\"inputs\":[{\"$n\":\"$v\"}]}" | grep -o '"isSuccess" *: *[a-z]*')"
echo "CES FLOW $(sf api request rest "$API/actions/custom/flow/runtime_industries_usage__CreateEmptySummaries" --target-org target 2>&1 | jq -c '{inputs:[.inputs[]? | {name,type,required}]}' 2>/dev/null | head -c 800)"
