#!/usr/bin/env bash
# Read-only: where the account statement Word file is stored, and its tokens
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] else .message end'; }
T=2dti800000075cTAAQ
echo "OBJS $(sf sobject list --target-org target --json | jq -c '[.result[] | select(test("DocumentTemplate|DocTemplate";"i"))]')"
echo "CDOC $(q "SELECT Id, DocumentTemplateId, ContentDocumentId, ContentDocument.Title, ContentDocument.FileExtension FROM DocumentTemplateContentDoc WHERE DocumentTemplateId = '$T'")"
echo "CV $(q "SELECT Id, Title, FileExtension, ContentDocumentId, CreatedDate FROM ContentVersion WHERE (Title LIKE '%AccStmt%' OR Title LIKE '%Statement%') AND IsLatest = true ORDER BY CreatedDate DESC LIMIT 6")"
CV=$(q "SELECT Id FROM ContentVersion WHERE ContentDocumentId IN (SELECT ContentDocumentId FROM DocumentTemplateContentDoc WHERE DocumentTemplateId = '$T') AND IsLatest = true" | jq -r '.[0].Id // empty')
if [ -n "$CV" ]; then
  sf api request rest "/services/data/v$ORG_API/sobjects/ContentVersion/$CV/VersionData" --target-org target > t.docx 2>/dev/null
  echo "DOCX $(ls -l t.docx | awk '{print $5}') TOKENS $(unzip -p t.docx word/document.xml 2>/dev/null | sed 's/<[^>]*>//g' | grep -o '{{[^}]*}}' | sort -u | tr '\n' ' ' | cut -c1-2500)"
fi
