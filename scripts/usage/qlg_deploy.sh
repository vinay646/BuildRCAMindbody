#!/usr/bin/env bash
# CHANGES QA: location groups - fields, permission set, copy flows, Add Locations action, per-group plan rule, Quote record page button
B=deploy/qlg/main/default
res() { jq -c '{status: .result.status, err: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | "\(.fullName): \(.problem)"], msg: (.message // null)}' 2>/dev/null; }
#echo "STEP1 FIELDS+PERMSET $(sf project deploy start --source-dir $B/objects --source-dir $B/permissionsets --target-org target --wait 30 --json 2>&1 | res)"
echo "STEP4 APEX+LWC $(sf project deploy start --source-dir $B/classes --source-dir $B/lwc --target-org target --wait 30 --json 2>&1 | res)"
echo "STEP2 FLOWS $(sf project deploy start --source-dir $B/flows --target-org target --wait 30 --json 2>&1 | res)"
#echo "STEP3 ACTION+PAGE $(sf project deploy start --source-dir $B/quickActions --source-dir $B/flexipages --target-org target --wait 30 --json 2>&1 | res)"
PS=$(sf data query --query "SELECT Id FROM PermissionSet WHERE Name='MB_Location_Groups'" --target-org target --json | jq -r '.result.records[0].Id // empty')
#for U in $(sf data query --query "SELECT Id FROM User WHERE IsActive = true AND Profile.Name = 'System Administrator'" --target-org target --json | jq -r '.result.records[].Id'); do
#  sf data create record --sobject PermissionSetAssignment --values "PermissionSetId=$PS AssigneeId=$U" --target-org target --json 2>&1 | jq -c '{user:"'$U'", status, err: .message}' 
#done
echo "FLOWS ACTIVE $(sf data query --query "SELECT ApiName, IsActive FROM FlowDefinitionView WHERE ApiName LIKE 'MB_%Location%' OR ApiName = 'MB_Quote_Line_One_Plan_No_Duplicates' OR ApiName = 'MB_Quote_Add_Locations' OR ApiName = 'Validate_Single_Bundle_Per_Quote'" --target-org target --json | jq -c '[.result.records[] | [.ApiName, .IsActive]]')"
