#!/usr/bin/env bash
# Read-only: v5 statement template tokens, Apex Dynamics payer, latest statement PDF text
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] else .message end'; }
echo "V5 TOKENS $(sf data query --query "SELECT Name, TokenPath FROM DocumentTemplateToken WHERE DocumentTemplateId = '2dti800000075kXAAQ'" --target-org target --json | jq -r '[.result.records[] | "\(.TokenPath): \(.Name)"] | join(" | ")')"
echo "V5 FILE $(q "SELECT ContentDocument.Title, ContentDocument.LatestPublishedVersionId FROM DocumentTemplateContentDoc WHERE DocumentTemplateId = '2dti800000075kXAAQ'")"
echo "APEX $(q "SELECT Id, Name, Payer__c, Resolved_Payer_Name__c FROM Account WHERE Name = 'Apex Dynamics'")"
ORG=$(sf org display --target-org target --json); TOK=$(echo "$ORG" | jq -r .result.accessToken); URL=$(echo "$ORG" | jq -r .result.instanceUrl)
CV=$(q "SELECT Id FROM ContentVersion WHERE Title LIKE 'Apex Dynamics_Statement%' ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].Id')
curl -s -H "Authorization: Bearer $TOK" "$URL/services/data/v$ORG_API/sobjects/ContentVersion/$CV/VersionData" -o s.pdf
echo "PDF $(python3 -c "
import re,zlib
d=open('s.pdf','rb').read(); out=[]
for m in re.finditer(rb'stream\r?\n(.*?)\r?\nendstream',d,re.S):
    try: t=zlib.decompress(m.group(1))
    except Exception: continue
    out+= [x.decode('latin1') for x in re.findall(rb'\(((?:[^()\\\\]|\\\\.)*)\)\s*Tj',t)]
print(' '.join(out)[:900])")"
