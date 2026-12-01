#!/usr/bin/env bash
# Read-only: recent renewal quotes, their opportunities, and Revenue Cloud error logs in the org
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end) else .message end'; }
echo "RENEWAL QUOTES $(q "SELECT QuoteNumber, Name, Status, CalculationStatus, LineItemCount, RLM_TermMonths__c, StartDate, Opportunity.Name, Opportunity.Type, Opportunity.StageName, Account.Name, CreatedBy.Name, CreatedDate FROM Quote WHERE OriginalActionType = 'Renew' ORDER BY CreatedDate DESC LIMIT 10")"
echo "AMEND QUOTES $(q "SELECT QuoteNumber, Status, CalculationStatus, Opportunity.Name, CreatedDate FROM Quote WHERE OriginalActionType = 'Amend' ORDER BY CreatedDate DESC LIMIT 3")"
echo "ERROR LOG FIELDS $(sf sobject describe --sobject RevenueTransactionErrorLog --target-org target --json 2>&1 | jq -c '[.result.fields[]?.name]')"
echo "ERROR LOGS $(q "SELECT Name, ErrorCode, ErrorMessage, Category, PrimaryRecordId, RelatedRecordId, CreatedDate, CreatedBy.Name FROM RevenueTransactionErrorLog ORDER BY CreatedDate DESC LIMIT 12")"
echo "ASYNC $(q "SELECT Id, Status, Type, Error__c FROM AsyncOperationTracker ORDER BY CreatedDate DESC LIMIT 5" | cut -c1-300) $(sf sobject describe --sobject AsyncOperationTracker --target-org target --json 2>&1 | jq -c '[.result.fields[]?.name]' | cut -c1-600)"
echo "RENEWAL OPPS $(q "SELECT Name, Type, StageName, Account.Name, CreatedDate, SyncedQuoteId FROM Opportunity WHERE Type LIKE '%Renew%' ORDER BY CreatedDate DESC LIMIT 6")"
echo "OPP TYPE VALUES $(sf sobject describe --sobject Opportunity --target-org target --json | jq -c '[.result.fields[] | select(.name=="Type") | .picklistValues[] | select(.active) | .value]')"
