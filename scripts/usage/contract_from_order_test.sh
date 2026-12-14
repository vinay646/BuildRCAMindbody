#!/usr/bin/env bash
# CHANGES QA (test order 00000394): createContract with the ORDER as source -> contract account? then link + activate the order
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "DESCRIBE $(sf api request rest "$API/actions/standard/createContract" --target-org target 2>&1 | jq -c '{inputs: [.inputs[]? | {name, type, sObjectType, description: (.description|.[0:200])}], outputs: [.outputs[]?.name]}')"
O=$(q "SELECT Id FROM Order WHERE OrderNumber='00000394'" | jq -r '.[0].Id')
R=$(sf api request rest "$API/actions/standard/createContract" --method POST --body "{\"inputs\":[{\"sourceId\":\"$O\"}]}" --target-org target 2>&1 | tr -d '\n'); echo "CREATE $(echo $R | head -c 800)"
C=$(echo "$R" | jq -r '.[0].outputValues.contractId // empty' 2>/dev/null)
[ -z "$C" ] && exit 0
sleep 5
echo "CONTRACT $(q "SELECT ContractNumber, Status, Account.Name, StartDate, EndDate, ContractTerm FROM Contract WHERE Id='$C'")"
echo "LINK $(sf api request rest "$API/sobjects/Order/$O" --method PATCH --body "{\"ContractId\":\"$C\"}" --target-org target 2>&1 | tr -d '\n' | head -c 500)"
echo "ACTIVATE $(sf api request rest "$API/sobjects/Order/$O" --method PATCH --body '{"Status":"Activated"}' --target-org target 2>&1 | tr -d '\n' | head -c 800)"
sleep 120
echo "ORDER $(q "SELECT OrderNumber, Status, Account.Name, Contract.ContractNumber, Contract.Account.Name FROM Order WHERE Id='$O'")"
echo "ACR $(q "SELECT Asset.Name, Asset.Account.Name, Contract.ContractNumber FROM AssetContractRelationship WHERE ContractId='$C' LIMIT 5")"
echo "BS $(q "SELECT BillingScheduleNumber, Status, BillingScheduleGroup.BillingArrangement.Name FROM BillingSchedule WHERE ReferenceEntityId='$O' LIMIT 3")"
echo "ROOT COUNT $(q "SELECT Name, Location_count__c FROM Account WHERE Id='001i800000DPZcbAAH'")"
