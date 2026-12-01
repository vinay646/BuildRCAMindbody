#!/usr/bin/env bash
# Read-only: how many subscription assets lack a renewal term
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)]'; }
echo "SUBSCRIPTION ASSETS $(q "SELECT COUNT(Id) n FROM Asset WHERE Product2.Family = 'Recurring' OR Product2.ProductCode IN ('MB-STR','MB-ACC','MB-ULT','MB-ENT')")"
echo "MISSING RENEWAL TERM $(q "SELECT COUNT(Id) n FROM Asset WHERE (Product2.Family = 'Recurring' OR Product2.ProductCode IN ('MB-STR','MB-ACC','MB-ULT','MB-ENT')) AND (RenewalTerm = null OR RenewalTermUnit = null)")"
echo "ASSET FLOWS $(sf data query --query "SELECT ApiName FROM FlowDefinitionView WHERE IsActive = true AND TriggerObjectOrEventLabel = 'Asset'" --target-org target --json | jq -c '[.result.records[].ApiName]')"
