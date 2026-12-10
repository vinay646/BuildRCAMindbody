#!/usr/bin/env bash
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
echo "RATE DT SYNC $(q "SELECT DeveloperName, SourceObject, Status, LastSyncDate, RefreshStatus, RefreshFailureReason, IsIncrementalSyncEnabled, LastIncrementalSyncDate, HasIncrementalSyncFailed, SourceConditionLogic, ConditionCriteria FROM DecisionTable WHERE SourceObject IN ('RateCardEntry','PriceBookRateCard')" | jq -c '[.[] | [.DeveloperName, .Status, .LastSyncDate, .RefreshStatus, .RefreshFailureReason, .IsIncrementalSyncEnabled, .LastIncrementalSyncDate, .HasIncrementalSyncFailed, .SourceConditionLogic, .ConditionCriteria]]')"
for dt in Rate_Card_Entries_2 Rate_Card_Entry_Resolution_Entries_2; do
  id=$(q "SELECT Id FROM DecisionTable WHERE DeveloperName='$dt'" | jq -r '.[0].Id')
  echo "$dt FILTERS $(q "SELECT SourceFieldName, Operator, Value, SequenceNumber FROM DecisionTblFieldSourceCond WHERE DecisionTableId='$id'" 2>&1 | head -c 800)"
  echo "$dt PARAMS $(q "SELECT FieldName, Usage, Operator, Sequence FROM DecisionTableParameter WHERE DecisionTableId='$id'" | jq -c '[.[] | [.FieldName, .Usage, .Operator]]')"
done
