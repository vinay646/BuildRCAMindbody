#!/usr/bin/env bash
# Read-only: how to re-rate a failed Usage Ratable Summary (actions, status values, flows)
API="/services/data/v$ORG_API"
rest() { sf api request rest "$API$1" --target-org target 2>/dev/null; }
echo "STANDARD ACTIONS $(rest /actions/standard | jq -c '[.actions[]? | select(.name|test("rat|usage|liable|summar";"i")) | {name,label}]')"
echo "CUSTOM DPE $(rest /actions/custom/dataProcessingEngineAction | jq -c '[.actions[]? | .name]')"
echo "URS STATUS $(rest /sobjects/UsageRatableSummary/describe | jq -c '[.fields[] | select(.name=="Status") | .picklistValues[] | .value], [.fields[] | select(.updateable) | .name]')"
echo "RATING REQUEST $(rest /sobjects/RatingRequest/describe | jq -c '{fields:[.fields[] | {name, updateable, createable}] | .[0:40]}' | head -c 2500)"
echo "RR RECORD $(sf data query --query "SELECT FIELDS(STANDARD) FROM RatingRequest WHERE Id='1Fri80000000hplCAA'" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | with_entries(select(.value != null))] // .message' | head -c 2000)"
echo "FLOWS $(sf data query --query "SELECT ApiName, Label, ProcessType FROM FlowDefinitionView WHERE IsActive = true AND (Label LIKE '%Rat%' OR Label LIKE '%Usage%' OR ApiName LIKE '%usage%')" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | {ApiName, Label, ProcessType}]')"
