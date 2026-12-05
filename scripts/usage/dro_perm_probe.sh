#!/usr/bin/env bash
# Read-only: compare permission sets / licenses of the CI user (orchestration works) and Vinay Prudhvi; list DRO / billing / collections permission sets
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
ME=$(sf org display user --target-org target --json | jq -r .result.id); V=$(q "SELECT Id FROM User WHERE Name = 'Vinay Prudhvi' AND IsActive = true" | jq -r '.[0].Id')
echo "USERS ci=$ME vinay=$V $(q "SELECT Name, Profile.Name FROM User WHERE Id IN ('$ME','$V')")"
for u in $ME $V; do echo "PS $u $(q "SELECT PermissionSet.Name, PermissionSet.Label, PermissionSetGroup.DeveloperName FROM PermissionSetAssignment WHERE AssigneeId = '$u' AND PermissionSet.IsOwnedByProfile = false" | jq -c '[.[] | (.PermissionSet.Name // .PermissionSetGroup.DeveloperName)]')"; done
for u in $ME $V; do echo "PSL $u $(q "SELECT PermissionSetLicense.DeveloperName FROM PermissionSetLicenseAssign WHERE AssigneeId = '$u'" | jq -c '[.[].PermissionSetLicense.DeveloperName]')"; done
echo "CANDIDATES $(q "SELECT Name, Label, NamespacePrefix, License.Name FROM PermissionSet WHERE IsOwnedByProfile = false AND (Name LIKE '%DRO%' OR Name LIKE '%Orchestr%' OR Name LIKE '%Fulfil%' OR Name LIKE '%Billing%' OR Name LIKE '%Collection%' OR Name LIKE '%Dunning%' OR Label LIKE '%Orchestrat%' OR Label LIKE '%Billing%' OR Label LIKE '%Collection%')")"
echo "AUTOPROC $(q "SELECT Id, Name FROM User WHERE Name = 'Automated Process'")"
