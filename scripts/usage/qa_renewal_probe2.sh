#!/usr/bin/env bash
# Read-only: Revenue Cloud error logs, renewal async jobs, and the renewal flow logic
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end) else .message end'; }
echo "ERROR LOGS $(q "SELECT ErrorLogNumber, ErrorCode, ErrorMessage, Category, PrimaryRecordId, RelatedRecordId, CreatedDate FROM RevenueTransactionErrorLog WHERE CreatedDate = LAST_N_DAYS:10 ORDER BY CreatedDate DESC LIMIT 15" | cut -c1-4000)"
echo "ASYNC $(q "SELECT AsyncOperationNumber, Status, JobType, StepName, FailedJobItems, Response, CreatedDate FROM AsyncOperationTracker WHERE CreatedDate = LAST_N_DAYS:10 AND (JobType LIKE '%enew%' OR JobType LIKE '%mend%') ORDER BY CreatedDate DESC LIMIT 10" | cut -c1-3000)"
echo "JOBTYPES $(q "SELECT JobType, Status, COUNT(Id) n FROM AsyncOperationTracker WHERE CreatedDate = LAST_N_DAYS:10 GROUP BY JobType, Status")"
echo "Q171 $(q "SELECT QuoteNumber, QuoteAccount.Name, OpportunityId, ContractId, Contract.ContractNumber FROM Quote WHERE QuoteNumber = '00000171'")"
FLOWS="Sync_Amendment_and_Renewal_Quotes_with_Opportunities" ./scripts/usage/qa_flow_detail.sh
