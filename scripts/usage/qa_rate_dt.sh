#!/usr/bin/env bash
# Read-only: rate-related decision tables, status and last refresh; rating procedure / discovery settings
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
echo "DT FIELDS $(sf api request rest "$API/sobjects/DecisionTable/describe" --target-org target 2>/dev/null | jq -c '[.fields[].name]')"
echo "RATE DTS $(q "SELECT Id, DeveloperName, MasterLabel, Status, SourceObject, LastSyncDate, RefreshMode, LastModifiedDate FROM DecisionTable WHERE DeveloperName LIKE '%Rate%' OR MasterLabel LIKE '%Rate%' OR SourceObject LIKE '%Rate%'")"
echo "RATE DTS2 $(q "SELECT Id, DeveloperName, Status, SourceObject, LastModifiedDate FROM DecisionTable WHERE DeveloperName LIKE '%Rate%' OR SourceObject LIKE '%Rate%'")"
echo "ALL DTS $(q "SELECT DeveloperName, SourceObject FROM DecisionTable" | jq -c '[.[] | [.DeveloperName, .SourceObject]]')"
echo "RATING PROCS $(sf data query --use-tooling-api --query "SELECT DeveloperName, ProcessType, LastModifiedDate FROM ExpressionSetDefinition" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | [.DeveloperName, .ProcessType, .LastModifiedDate[0:16]]]')"
