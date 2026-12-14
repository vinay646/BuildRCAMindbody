#!/usr/bin/env bash
# CHANGES QA: deploy MbLocationsUnder + MB_Quote_Add_Locations (locations under the quote's account); test each hierarchy level
B=deploy/qlg/main/default; API="/services/data/v$ORG_API"
res() { jq -c '{status: .result.status, err: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | "\(.fullName): \(.problem)"]}' 2>/dev/null; }
echo "DEPLOY APEX $(sf project deploy start --source-dir $B/classes/MbLocationsUnder.cls --source-dir $B/classes/MbLocationsUnderTest.cls --target-org target --wait 30 --json 2>&1 | res)"
echo "DEPLOY FLOW $(sf project deploy start --source-dir $B/flows/MB_Quote_Add_Locations.flow-meta.xml --target-org target --wait 30 --json 2>&1 | res)"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "TEST TREE $(q "SELECT Name, Account_Level__c, Parent.Name FROM Account WHERE Root_Account__c='001i800000DPZcbAAH' OR Id='001i800000DPZcbAAH'")"
NIKE=$(q "SELECT Id, Name FROM Account WHERE Name LIKE 'Nike Corporate%' AND Account_Level__c='Corporate' LIMIT 1"); echo "NIKE $NIKE"
NID=$(echo "$NIKE" | jq -r '.[0].Id // empty')
NREG=$(q "SELECT Id FROM Account WHERE ParentId='$NID' LIMIT 1" | jq -r '.[0].Id // empty')
for A in 001i800000DPZcbAAH 001i800000DOqCVAA1 001i800000DPRtaAAH 001i800000DPUcxAAH $NID $NREG; do
  N=$(q "SELECT Name, Account_Level__c FROM Account WHERE Id='$A'" | jq -c '.[0]')
  R=$(sf api request rest "$API/actions/custom/apex/MbLocationsUnder" --method POST --body "{\"inputs\":[{\"accountId\":\"$A\"}]}" --target-org target 2>&1 | jq -c '.[0] | if .isSuccess then [.outputValues.locations[]? | "\(.Account_Level__c): \(.Name) | \(.Site // "")"] else .errors end' 2>/dev/null)
  echo "UNDER $N -> $(echo "$R" | jq 'length' 2>/dev/null) : $(echo "$R" | head -c 700)"
done
./scripts/usage/ui_locations_nike.sh
