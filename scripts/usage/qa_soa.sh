#!/usr/bin/env bash
# Read-only: document templates and data mappings that could produce the account statement
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] else .message end'; }
echo "TEMPLATES $(q "SELECT Name, Type, IsActive, ExtractOmniDataTransformName, TokenMappingType, LastModifiedDate FROM DocumentTemplate ORDER BY LastModifiedDate DESC LIMIT 15" | jq -c '[.[] | [.Name, .IsActive, .ExtractOmniDataTransformName, .TokenMappingType, .LastModifiedDate[0:10]]]')"
echo "DT $(q "SELECT Id, Name, Type, IsActive, LastModifiedDate FROM OmniDataTransform WHERE LastModifiedDate = LAST_N_DAYS:20 OR Name LIKE '%ccount%' OR Name LIKE '%SOA%'" | jq -c '[.[] | [.Id, .Name, .Type, .IsActive, .LastModifiedDate[0:10]]]')"
for id in $(q "SELECT Id FROM OmniDataTransform WHERE (Name LIKE '%tatement%' OR Name LIKE '%SOA%' OR Name LIKE '%ccount%') AND IsActive = true" | jq -r '.[].Id'); do
 echo "ITEMS $id $(q "SELECT InputObjectName, InputFieldName, OutputFieldName FROM OmniDataTransformItem WHERE OmniDataTransformationId = '$id'" | jq -c '[.[] | select(((.InputFieldName//"")+(.OutputFieldName//"")) | test("ayer|Name|Account";"i")) | [.InputObjectName, .InputFieldName, .OutputFieldName]]' | cut -c1-1800)"
done
echo "SOA RUNS $(q "SELECT AsyncOperationNumber, Status, Response FROM AsyncOperationTracker WHERE JobType = 'StatementOfAccountGeneration' ORDER BY CreatedDate DESC LIMIT 2" | cut -c1-700)"
