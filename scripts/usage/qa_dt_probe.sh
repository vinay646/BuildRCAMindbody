#!/usr/bin/env bash
# Read-only: statement template tokens and the Word text around tokens / payer
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] else .message end'; }
T=2dti800000075cTAAQ
F=$(sf sobject describe --sobject DocumentTemplateToken --target-org target --json | jq -r '[.result.fields[].name] | join(",")'); echo "TOKEN FIELDS $F"
echo "TOKENS $(q "SELECT $F FROM DocumentTemplateToken WHERE DocumentTemplateId = '$T'" | jq -c '[.[] | del(.OwnerId,.CreatedById,.LastModifiedById,.SystemModstamp,.CreatedDate,.LastModifiedDate,.IsDeleted,.CurrencyIsoCode,.DocumentTemplateId)]' | cut -c1-3000)"
ORG=$(sf org display --target-org target --json); TOK=$(echo "$ORG" | jq -r .result.accessToken); URL=$(echo "$ORG" | jq -r .result.instanceUrl)
for cv in 068i8000001xqTRAAY 068i8000001xwgvAAA; do
  curl -s -H "Authorization: Bearer $TOK" "$URL/services/data/v$ORG_API/sobjects/ContentVersion/$cv/VersionData" -o t.docx
  echo "DOC $cv $(file -b t.docx | cut -c1-40) | $(unzip -p t.docx word/document.xml 2>/dev/null | sed 's/<\/w:p>/\n/g; s/<[^>]*>//g' | grep -iE '\{|payer|account' | head -25 | tr '\n' '|' | cut -c1-2500)"
done
