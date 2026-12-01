#!/usr/bin/env bash
# Read-only: DocumentTemplate structure for the account statement template + mapper state
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] else .message end'; }
echo "FIELDS $(sf sobject describe --sobject DocumentTemplate --target-org target --json | jq -c '[.result.fields[] | select(.createable) | .name]')"
T=$(q "SELECT Id FROM DocumentTemplate WHERE Name = 'DefaultAccStmtTemplate' AND IsActive = true" | jq -r '.[0].Id')
echo "TEMPLATE $T $(q "SELECT Name, Type, VersionNumber, IsActive, TokenMappingType, TokenMappingMethodType, UsageType, ExtractOmniDataTransformName, CustomClassName, DocumentGenerationMechanism FROM DocumentTemplate WHERE Id = '$T'" | cut -c1-800)"
echo "CONTENT LEN $(sf data query --query "SELECT Content FROM DocumentTemplate WHERE Id = '$T'" --target-org target --json 2>&1 | jq -r '.result.records[0].Content // "" | length')"
echo "FILES $(q "SELECT ContentDocumentId, ContentDocument.Title, ContentDocument.FileExtension, ContentDocument.ContentSize FROM ContentDocumentLink WHERE LinkedEntityId = '$T'")"
echo "MAPPER $(q "SELECT Name, IsActive FROM OmniDataTransform WHERE Name = 'MBAccountStatement'")"
