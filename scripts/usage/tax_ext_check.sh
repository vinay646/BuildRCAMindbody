#!/usr/bin/env bash
# READ ONLY: tax engine provider options (no credential fields)
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[] | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR: " + .message) end'; }
echo "TAXENGINE PICKLISTS $(sf sobject describe --sobject TaxEngine --target-org target --json | jq -c '[.result.fields[] | select(.type=="picklist") | {n:.name, l:.label, v:[.picklistValues[] | {v:.value, l:.label}]}]')"
echo "TAXENGINE FIELDS $(sf sobject describe --sobject TaxEngine --target-org target --json | jq -c '[.result.fields[] | {n:.name, t:.type}]')"
echo "PROVIDER FIELDS $(sf sobject describe --sobject TaxEngineProvider --target-org target --json | jq -c '[.result.fields[] | {n:.name, t:.type, v:[.picklistValues[]?.value]}]')"
echo "ENGINES $(q "SELECT TaxEngineName, Status, TaxEngineProvider.DeveloperName, TaxEngineProvider.MasterLabel FROM TaxEngine")"
echo "PROVIDERS $(q "SELECT DeveloperName, MasterLabel, TaxEngineAdapter.Name FROM TaxEngineProvider")"
echo "TAX APEX $(sf data query --use-tooling-api --query "SELECT Name, NamespacePrefix FROM ApexClass WHERE Name LIKE '%Tax%'" --target-org target --json | jq -c '[.result.records[] | .Name]')"
