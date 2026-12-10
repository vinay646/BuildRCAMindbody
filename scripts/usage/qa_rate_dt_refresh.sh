#!/usr/bin/env bash
# CHANGES org cache: full refresh of the rate card decision tables (stale since 28 Nov), then show sync status
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
n=$(sf api request rest "$API/actions/standard/refreshDecisionTable" --target-org target 2>/dev/null | jq -r '.inputs[0].name')
for dn in Rate_Card_Entries_2 Rate_Card_Entry_Resolution_Entries_2 Pricebook_Rate_Card_Decision_Table; do
  id=$(q "SELECT Id FROM DecisionTable WHERE DeveloperName='$dn'" | jq -r '.[0].Id'); v=$id; echo "$n" | grep -qi name && v=$dn
  echo "REFRESH $dn => $(sf api request rest "$API/actions/standard/refreshDecisionTable" --method POST --body "{\"inputs\":[{\"$n\":\"$v\"}]}" --target-org target 2>&1 | tr -d '\n' | head -c 300)"
done
sleep 60
echo "AFTER $(q "SELECT DeveloperName, LastSyncDate, RefreshStatus, RefreshFailureReason FROM DecisionTable WHERE SourceObject IN ('RateCardEntry','PriceBookRateCard')" | jq -c '[.[] | [.DeveloperName, .LastSyncDate, .RefreshStatus, .RefreshFailureReason]]')"
