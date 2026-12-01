#!/usr/bin/env bash
# Read-only: statement template versions, mapper link, tokens; latest statement files
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] else .message end'; }
echo "VERSIONS $(q "SELECT Id, VersionNumber, IsActive, ExtractOmniDataTransformName, MapperOmniDataTransformName, TokenMappingMethodType, LastModifiedDate FROM DocumentTemplate WHERE Name = 'DefaultAccStmtTemplate' ORDER BY VersionNumber" | jq -c '[.[] | [.Id, .VersionNumber, .IsActive, .ExtractOmniDataTransformName, .MapperOmniDataTransformName, .TokenMappingMethodType, .LastModifiedDate[11:16]]]')"
A=$(q "SELECT Id FROM DocumentTemplate WHERE Name = 'DefaultAccStmtTemplate' AND IsActive = true" | jq -r '.[0].Id')
echo "ACTIVE TOKENS $(sf data query --query "SELECT Name, TokenPath FROM DocumentTemplateToken WHERE DocumentTemplateId = '$A'" --target-org target --json | jq -r '[.result.records[] | select(.TokenPath | test("Header|^$") or (.Name|test("ayer"))) | "\(.TokenPath): \(.Name)"] | join(" | ")')"
echo "MAPPER $(q "SELECT Name, IsActive FROM OmniDataTransform WHERE Name = 'MBAccountStatement'") $(q "SELECT InputFieldName, FilterValue, OutputFieldName FROM OmniDataTransformItem WHERE OmniDataTransformation.Name = 'MBAccountStatement'" | jq -c '[.[] | [.InputFieldName, .FilterValue, .OutputFieldName]]')"
echo "STATEMENTS $(q "SELECT Title, CreatedDate FROM ContentVersion WHERE Title LIKE '%Statement%' AND FileExtension = 'pdf' ORDER BY CreatedDate DESC LIMIT 3" | jq -c '[.[] | [.Title, .CreatedDate[11:16]]]')"
echo "SOA JOBS $(q "SELECT Status, Response, CreatedDate FROM AsyncOperationTracker WHERE JobType = 'StatementOfAccountGeneration' ORDER BY CreatedDate DESC LIMIT 2" | cut -c1-600)"
