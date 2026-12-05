#!/usr/bin/env bash
# Tries to activate test order 00000261 (QA LOC) once and prints the full error; shows order/account billing fields
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
O=$(q "SELECT Id, AccountId, Billing_Account__c, BillToContactId, Status FROM Order WHERE OrderNumber = '00000261'"); echo "ORDER $O"; OID=$(echo "$O" | jq -r '.[0].Id')
sf api request rest "$API/sobjects/Order/$OID" --method PATCH --body '{"Status":"Activated"}' --target-org target 2>&1 | head -c 2500; echo
echo "BAREQ $(sf sobject describe --sobject BillingArrangement --target-org target --json | jq -c '[.result.fields[] | select(.nillable==false and .createable==true and .defaultedOnCreate==false) | .name]')"
echo "BALREQ $(sf sobject describe --sobject BillingArrangementLine --target-org target --json | jq -c '[.result.fields[] | select(.nillable==false and .createable==true and .defaultedOnCreate==false) | .name]')"
echo "WORKING $(q "SELECT Order__r.OrderNumber, Main_Account__r.Name, CreatedDate FROM BillingArrangement ORDER BY CreatedDate DESC LIMIT 2")"
