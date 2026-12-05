#!/usr/bin/env bash
# CHANGES the org: assigns the standard "Submit Transactions and Orchestrate User" permission set (and its license) to the CI / admin user
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
U=$(sf org display user --target-org target --json | jq -r .result.id)
PS=$(q "SELECT Id, LicenseId, License.Name FROM PermissionSet WHERE Name = 'DROOrchestrateTransactionUser'"); echo "PS $PS"
LIC=$(q "SELECT Id, DeveloperName, MasterLabel, TotalLicenses, UsedLicenses FROM PermissionSetLicense WHERE MasterLabel = 'Fulfillment User PSL' OR DeveloperName LIKE '%Fulfillment%'"); echo "PSL $LIC"
LID=$(echo "$LIC" | jq -r '.[] | select(.MasterLabel=="Fulfillment User PSL") | .Id' | head -1)
[ -n "$LID" ] && echo "ASSIGN_PSL $(sf data create record -s PermissionSetLicenseAssign -v "AssigneeId=$U PermissionSetLicenseId=$LID" --target-org target --json 2>&1 | jq -c '{status, message}')"
echo "ASSIGN_PS $(sf data create record -s PermissionSetAssignment -v "AssigneeId=$U PermissionSetId=$(echo "$PS" | jq -r '.[0].Id')" --target-org target --json 2>&1 | jq -c '{status, message}')"
echo "NOW $(q "SELECT PermissionSet.Name FROM PermissionSetAssignment WHERE AssigneeId = '$U' AND PermissionSet.Name = 'DROOrchestrateTransactionUser'")"
