#!/usr/bin/env bash
# Read-only: statement of account templates / data mappings and Resolved Payer Name mapping
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] else .message end'; }
echo "TEMPLATES $(q "SELECT Id, Name, Type, IsActive, ExtractOmniDataTransformName, TokenList FROM DocumentTemplate WHERE Name LIKE '%tatement%'" | cut -c1-1500)"
echo "DT $(q "SELECT Id, Name, Type, IsActive, LastModifiedDate FROM OmniDataTransform WHERE Name LIKE '%tatement%'")"
for id in $(q "SELECT Id FROM OmniDataTransform WHERE Name LIKE '%tatement%'" | jq -r '.[].Id'); do
 echo "ITEMS $id $(q "SELECT InputObjectName, InputFieldName, OutputFieldName, FilterValue FROM OmniDataTransformItem WHERE OmniDataTransformationId = '$id'" | jq -c '[.[] | [.InputObjectName, .InputFieldName, .OutputFieldName]]' | cut -c1-2500)"
done
echo "FIELD $(sf sobject describe --sobject Account --target-org target --json | jq -c '.result.fields[] | select(.name|test("Resolved_Payer")) | {name, type, calculatedFormula: (.calculatedFormula//""|.[0:120])}')"
