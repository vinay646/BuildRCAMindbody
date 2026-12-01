#!/usr/bin/env bash
# CREATES a renewal quote in QA (one active asset on a test account) and reports what the renewal produced; also prints error log details
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end) else .message end'; }
echo "CONFIG ERRORS $(q "SELECT ErrorLogNumber, PrimaryRecordId, ConfiguratorErrorMessage FROM RevenueTransactionErrorLog WHERE Category = 'ConfiguratorAPI' AND CreatedDate = LAST_N_DAYS:3 ORDER BY CreatedDate DESC LIMIT 4" | cut -c1-2500)"
IDS=$(q "SELECT PrimaryRecordId FROM RevenueTransactionErrorLog WHERE Category = 'ConfiguratorAPI' AND CreatedDate = LAST_N_DAYS:3" | jq -r '[.[].PrimaryRecordId] | unique | map("'"'"'"+.+"'"'"'") | join(",")')
echo "ERROR QUOTES $(q "SELECT QuoteNumber, OriginalActionType, Status, CreatedBy.Name FROM Quote WHERE Id IN ($IDS)")"
echo "DRO ERRORS $(q "SELECT ErrorLogNumber, Category, PrimaryRecordId, CreatedDate, ErrorMessage FROM RevenueTransactionErrorLog WHERE Category LIKE '%DRO%' AND CreatedDate = LAST_N_DAYS:10 ORDER BY CreatedDate DESC LIMIT 5" | cut -c1-1500)"
# a renewable asset: active, has an end date, on an account with an activated contract
A=$(q "SELECT Id, Name, Account.Name, LifecycleEndDate, CurrentQuantity FROM Asset WHERE LifecycleEndDate != null AND CurrentQuantity > 0 AND Product2.ProductCode IN ('MB-ULT','MB-ACC','MB-STR') AND Account.Name LIKE '%Test%' ORDER BY CreatedDate DESC LIMIT 1")
echo "ASSET $A"; AID=$(echo "$A" | jq -r '.[0].Id // empty')
[ -z "$AID" ] && { echo "no asset"; exit 0; }
echo "CONTRACT LINKS $(q "SELECT Id, ContractNumber, Status, EndDate FROM Contract WHERE AccountId IN (SELECT AccountId FROM Asset WHERE Id = '$AID')")"
R=$(sf api request rest "$API/actions/standard/initiateRenewal" --method POST --body "{\"inputs\":[{\"renewAssetIds\":[\"$AID\"],\"renewOutputType\":\"Quote\"}]}" --target-org target 2>&1)
echo "RENEW CALL $(echo "$R" | jq -c '.[0] | {isSuccess, outputValues, errors}' 2>/dev/null || echo "$R" | head -c 500)"
QID=$(echo "$R" | jq -r '.[0].outputValues.renewRecordId // empty' 2>/dev/null)
sleep 60
echo "RENEWAL QUOTE $(q "SELECT QuoteNumber, Status, CalculationStatus, OriginalActionType, OpportunityId, Opportunity.Name, ContractId, AccountId, QuoteAccount.Name, RLM_TermMonths__c, StartDate, LineItemCount FROM Quote WHERE Id = '$QID'")"
echo "NEW ERRORS $(q "SELECT ErrorLogNumber, Category, ErrorMessage, ConfiguratorErrorMessage FROM RevenueTransactionErrorLog WHERE CreatedDate = LAST_N_DAYS:1 AND (PrimaryRecordId = '$QID' OR PrimaryRecordId = '$AID') ORDER BY CreatedDate DESC LIMIT 3" | cut -c1-1500)"
echo "ASYNC $(q "SELECT AsyncOperationNumber, JobType, Status, Response FROM AsyncOperationTracker WHERE CreatedDate = TODAY ORDER BY CreatedDate DESC LIMIT 3" | cut -c1-1200)"
