#!/usr/bin/env bash
# CHANGES QA: MBAccountStatement payer row gets a fixed default "MAPPER-TEST" (diagnostic)
ID=$(sf data query --query "SELECT Id FROM OmniDataTransformItem WHERE OmniDataTransformation.Name = 'MBAccountStatement' AND InputFieldName = 'Account:Resolved_Payer_Name__c'" --target-org target --json | jq -r '.result.records[0].Id')
echo "FIELDS $(sf sobject describe --sobject OmniDataTransformItem --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Default|Formula";"i")) | .name]')"
echo "UPDATE $(sf data update record --sobject OmniDataTransformItem --record-id $ID --values "DefaultValue='MAPPER-TEST'" --target-org target --json 2>&1 | jq -c '{status, message}')"
