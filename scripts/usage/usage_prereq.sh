#!/usr/bin/env bash
# Read-only: consumption-management prerequisites from Salesforce Help (via the skills library)
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .result then [.result.records[]? | del(.attributes)] else .message end'; }
echo "FLOWS $(q "SELECT ApiName, Label, ProcessType, TriggerType, IsActive FROM FlowDefinitionView WHERE Label LIKE '%Entitlement%' OR Label LIKE '%Usage%' OR Label LIKE '%Liable%' OR Label LIKE '%Ratable%' OR ApiName LIKE 'RLM_Orchestrate%'" | jq -c 'if type=="array" then [.[] | [.ApiName, .Label, .TriggerType, .IsActive]] else . end')"
echo "FLOW RUN MODE $(sf data query --use-tooling-api --query "SELECT Definition.DeveloperName, VersionNumber, Status, RunInMode FROM Flow WHERE Definition.DeveloperName = 'RLM_OrchestrateUsageManagement' AND Status='Active'" --target-org target --json 2>&1 | jq -c '[.result.records[]? | [.Definition.DeveloperName, .VersionNumber, .RunInMode]] // .message')"
echo "TJ QUANTITY SCALE $(sf api request rest "/services/data/v$ORG_API/sobjects/TransactionJournal/describe" --target-org target 2>/dev/null | jq -c '[.fields[] | select(.name=="Quantity") | {scale, precision}]')"
W=$(mktemp -d); cd $W; sf project generate --name s >/dev/null 2>&1; cd s
for s in DataProcessingEngine DataPipelines; do sf project retrieve start --metadata "Settings:$s" --target-org target >/dev/null 2>&1; done
for f in $(find force-app -name '*.settings-meta.xml'); do echo "SETTINGS $(basename $f): $(sed -e 's/^ *//' $f | grep -v '^<?xml' | tr -d '\n' | head -c 600)"; done
echo "ADMIN CURRENCY $(q "SELECT Name, DefaultCurrencyIsoCode FROM User WHERE Id='005i80000027BK9AAM'")"
