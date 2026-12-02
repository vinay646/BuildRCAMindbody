#!/usr/bin/env bash
# CHANGES QA: assigns permission set MB_Quote_Recommendations to every active standard user who does not have it
PS=$(sf data query --query "SELECT Id FROM PermissionSet WHERE Name = 'MB_Quote_Recommendations'" --target-org target --json | jq -r '.result.records[0].Id')
n=0; for u in $(sf data query --query "SELECT Id FROM User WHERE IsActive = true AND UserType = 'Standard' AND Id NOT IN (SELECT AssigneeId FROM PermissionSetAssignment WHERE PermissionSetId = '$PS')" --target-org target --json | jq -r '.result.records[].Id'); do
  sf data create record --sobject PermissionSetAssignment --values "AssigneeId=$u PermissionSetId=$PS" --target-org target --json >/dev/null 2>&1 && n=$((n+1)); done
echo "ASSIGNED $n users"
