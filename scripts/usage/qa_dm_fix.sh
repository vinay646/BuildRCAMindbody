#!/usr/bin/env bash
# CHANGES QA: MBAccountStatement payer output path -> accountStatementHeader:ResolvedPayerName
ID=$(sf data query --query "SELECT Id FROM OmniDataTransformItem WHERE OmniDataTransformation.Name = 'MBAccountStatement' AND InputFieldName = 'Account:Resolved_Payer_Name__c'" --target-org target --json | jq -r '.result.records[0].Id')
echo "UPDATE $(sf data update record --sobject OmniDataTransformItem --record-id $ID --values "OutputFieldName='accountStatementHeader:ResolvedPayerName'" --target-org target --json 2>&1 | jq -c '{status, message}')"
echo "NOW $(sf data query --query "SELECT InputFieldName, OutputFieldName FROM OmniDataTransformItem WHERE OmniDataTransformation.Name = 'MBAccountStatement'" --target-org target --json | jq -c '[.result.records[] | [.InputFieldName, .OutputFieldName]]')"
