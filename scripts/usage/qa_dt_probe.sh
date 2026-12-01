#!/usr/bin/env bash
# Read-only: statement template tokens (DocumentTemplateToken) and the Word text around tokens / payer
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] else .message end'; }
T=2dti800000075cTAAQ
echo "TOKENS $(q "SELECT Name, Token, TokenType, JsonPath FROM DocumentTemplateToken WHERE DocumentTemplateId = '$T'" | cut -c1-2500)"
for cv in 068i8000001xqTRAAY 068i8000001xwgvAAA; do
  sf api request rest "/services/data/v$ORG_API/sobjects/ContentVersion/$cv/VersionData" --target-org target > t.docx 2>/dev/null
  echo "DOC $cv $(unzip -p t.docx word/document.xml 2>/dev/null | sed 's/<\/w:p>/\n/g; s/<[^>]*>//g' | grep -iE '\{|\}|payer|account name|%' | head -25 | tr '\n' '|' | cut -c1-2500)"
done
