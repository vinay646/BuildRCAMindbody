#!/usr/bin/env bash
# READ ONLY (no credential fields)
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[] | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR: " + .message) end'; }
echo "TYPE VALUES $(sf sobject describe --sobject TaxEngine --target-org target --json | jq -c '[.result.fields[] | select(.name=="Type") | .picklistValues[] | {v:.value, l:.label, active}]')"
echo "ENGINES $(q "SELECT TaxEngineName, Type, Status, DecisionTable.DeveloperName, CustomMetadataTypeApiName, ShouldCaptureTaxesAtHeader, TaxEngineProvider.DeveloperName, LastModifiedBy.Name, LastModifiedDate FROM TaxEngine")"
echo "PROVIDERS $(q "SELECT DeveloperName, MasterLabel, ApexAdapter.Name, CustomMetadataTypeApiName FROM TaxEngineProvider")"
echo "TREATMENT ENGINE $(q "SELECT Name, Status, TaxEngine.TaxEngineName FROM TaxTreatment WHERE Status='Active'")"
