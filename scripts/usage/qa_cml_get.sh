#!/usr/bin/env bash
# Read-only: finds the Mindbody Plans CML file (linked to the expression set version) and prints it
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)]'; }
for id in 9QMi80000003uvJGAQ 9QLi800000078GzGAI; do echo "LINKS $id $(q "SELECT ContentDocumentId, ContentDocument.Title, ContentDocument.FileExtension, ContentDocument.LatestPublishedVersionId FROM ContentDocumentLink WHERE LinkedEntityId = '$id'")"; done
CV=$(q "SELECT ContentDocument.LatestPublishedVersionId FROM ContentDocumentLink WHERE LinkedEntityId = '9QMi80000003uvJGAQ'" | jq -r '.[0].ContentDocument.LatestPublishedVersionId // empty')
[ -z "$CV" ] && CV=$(q "SELECT Id FROM ContentVersion WHERE (Title LIKE '%Mindbody_Plans%' OR Title LIKE '%Mindbody Plans%' OR FileExtension = 'cml') AND IsLatest = true ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].Id // empty')
echo "CV $CV"
ORG=$(sf org display --target-org target --json); TOK=$(echo "$ORG" | jq -r .result.accessToken); URL=$(echo "$ORG" | jq -r .result.instanceUrl)
[ -n "$CV" ] && { echo "BEGIN_CML"; curl -s -H "Authorization: Bearer $TOK" "$URL/services/data/v$ORG_API/sobjects/ContentVersion/$CV/VersionData" | base64 -w 0; echo; echo "END_CML"; }
