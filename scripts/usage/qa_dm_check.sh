#!/usr/bin/env bash
# Read-only: Data Mappers changed today and their output mappings
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] else .message end'; }
echo "DM $(q "SELECT Id, Name, Type, IsActive, VersionNumber, LastModifiedBy.Name, LastModifiedDate FROM OmniDataTransform WHERE LastModifiedDate = TODAY" | jq -c '[.[] | [.Id, .Name, .Type, .IsActive, .VersionNumber, .LastModifiedDate[11:16]]]')"
for id in $(q "SELECT Id FROM OmniDataTransform WHERE LastModifiedDate = TODAY AND (NOT Name LIKE 'BillingDocument%')" | jq -r '.[].Id'); do
 echo "ITEMS $id $(q "SELECT InputObjectName, InputFieldName, FilterOperator, FilterValue, OutputFieldName, OutputObjectName FROM OmniDataTransformItem WHERE OmniDataTransformationId = '$id'" | jq -c '[.[] | [.InputObjectName, .InputFieldName, .FilterOperator, .FilterValue, .OutputFieldName, .OutputObjectName]]')"
done
