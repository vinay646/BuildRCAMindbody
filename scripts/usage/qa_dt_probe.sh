#!/usr/bin/env bash
# Read-only: all token names of the active statement template (path: name)
sf data query --query "SELECT Name, TokenPath FROM DocumentTemplateToken WHERE DocumentTemplateId = '2dti800000075cTAAQ' ORDER BY TokenPath, Name" --target-org target --json | jq -r '[.result.records[] | "\(.TokenPath): \(.Name)"] | join(" | ")'
echo "FLS $(sf data query --query "SELECT Parent.Name, PermissionsRead FROM FieldPermissions WHERE Field = 'Account.Resolved_Payer_Name__c'" --target-org target --json | jq -c '[.result.records[] | [.Parent.Name, .PermissionsRead]]')"
