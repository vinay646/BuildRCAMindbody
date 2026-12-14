#!/usr/bin/env bash
# CHANGES QA: deploy the 3 location activation flows; run MB_Location_Order_Activate_Run on test orders 00000396 / 00000397 (Draft)
B=deploy/qlg/main/default; API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "DEPLOY $(sf project deploy start --source-dir $B/flows/MB_Location_Order_Activate_Run.flow-meta.xml --source-dir $B/flows/MB_Location_Order_Activate.flow-meta.xml --source-dir $B/flows/MB_Location_Order_Activate_Retry.flow-meta.xml --target-org target --wait 30 --json 2>&1 | jq -c '{status: .result.status, err: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | "\(.fullName): \(.problem)"]}')"
for N in 00000396 00000397; do
  O=$(q "SELECT Id FROM Order WHERE OrderNumber='$N'" | jq -r '.[0].Id')
  echo "RUN $N $(sf api request rest "$API/actions/custom/flow/MB_Location_Order_Activate_Run" --method POST --body "{\"inputs\":[{\"orderId\":\"$O\"}]}" --target-org target 2>&1 | jq -c '.[0] | {isSuccess, errors, out: .outputValues.result}' 2>/dev/null)"
done
sleep 150
echo "ORDERS $(q "SELECT OrderNumber, Status, Account.Name, Billing_Account__r.Name, Contract.ContractNumber, Contract.Account.Name, Contract.Status, Contract.ContractTerm, Contract.EndDate FROM Order WHERE OrderNumber IN ('00000396','00000397')")"
echo "TASKS $(q "SELECT What.Name, Subject, Status, Description FROM Task WHERE Subject='Location Order Activation - Action Required' AND CreatedDate = TODAY")"
echo "ACR $(q "SELECT Contract.ContractNumber, Asset.Name, Asset.Account.Name FROM AssetContractRelationship WHERE Contract.Account.Name LIKE 'Groups Test%town 12120545' AND CreatedDate = TODAY AND Asset.Product2.ProductCode IN ('MB-ACC','MB-DCV')")"
echo "BS $(q "SELECT BillingScheduleNumber, Status, BillingScheduleGroup.BillingArrangement.Name, Location_Account__r.Name FROM BillingSchedule WHERE ReferenceEntityId IN (SELECT Id FROM Order WHERE OrderNumber IN ('00000396','00000397')) LIMIT 4")"
