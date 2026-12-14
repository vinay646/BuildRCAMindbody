#!/usr/bin/env bash
# CHANGES QA (test order 00000394, contract 800i8000007U9LBAA0): term + activate contract, then activate order; check assets / billing / count
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
C=800i8000007U9LBAA0; O=$(q "SELECT Id FROM Order WHERE OrderNumber='00000394'" | jq -r '.[0].Id')
echo "TERM $(sf api request rest "$API/sobjects/Contract/$C" --method PATCH --body '{"ContractTerm":12}' --target-org target 2>&1 | tr -d '\n' | head -c 500)"
echo "CACT $(sf api request rest "$API/sobjects/Contract/$C" --method PATCH --body '{"Status":"Activated"}' --target-org target 2>&1 | tr -d '\n' | head -c 500)"
echo "CONTRACT $(q "SELECT ContractNumber, Status, Account.Name, StartDate, EndDate, ContractTerm FROM Contract WHERE Id='$C'")"
echo "ACTIVATE $(sf api request rest "$API/sobjects/Order/$O" --method PATCH --body '{"Status":"Activated"}' --target-org target 2>&1 | tr -d '\n' | head -c 800)"
sleep 150
echo "ORDER $(q "SELECT OrderNumber, Status, Account.Name, Billing_Account__r.Name, Contract.ContractNumber FROM Order WHERE Id='$O'")"
echo "ACR $(q "SELECT Asset.Name, Asset.Account.Name FROM AssetContractRelationship WHERE ContractId='$C' LIMIT 5")"
echo "BS $(q "SELECT BillingScheduleNumber, Status, BillingScheduleGroup.BillingArrangement.Name FROM BillingSchedule WHERE ReferenceEntityId='$O' LIMIT 3")"
echo "ROOT COUNT $(q "SELECT Name, Location_count__c FROM Account WHERE Id='001i800000DPZcbAAH'")"
