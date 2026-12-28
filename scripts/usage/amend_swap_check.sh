#!/usr/bin/env bash
# READ ONLY: amendment swap (tier change) issues
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "AMEND QUOTES $(q "SELECT Id, QuoteNumber, Name, Status, CalculationStatus, CreatedBy.Name, CreatedDate, Account.Name FROM Quote WHERE OriginalActionType = 'Amend' AND CreatedDate = LAST_N_DAYS:7 ORDER BY CreatedDate DESC LIMIT 12")"
echo "RTEL $(q "SELECT Name, PrimaryRecordId, ErrorMessage, CreatedDate, CreatedBy.Name FROM RevenueTransactionErrorLog WHERE CreatedDate = LAST_N_DAYS:7 ORDER BY CreatedDate DESC LIMIT 25")"
for QID in $(q "SELECT Id FROM Quote WHERE OriginalActionType = 'Amend' AND CreatedDate = LAST_N_DAYS:7 ORDER BY CreatedDate DESC LIMIT 6" | jq -r '.[].Id'); do
  echo "LINES $QID $(q "SELECT Product2.ProductCode, Quantity, StartQuantity, NetUnitPrice, TotalPrice, StartDate, EndDate, AssetId, SalesTransactionActionType__c FROM QuoteLineItem WHERE QuoteId='$QID' AND Product2.ProductCode LIKE 'MB-%' AND (NOT Product2.ProductCode LIKE 'MB-F-%') LIMIT 12" 2>&1)"
done
echo "QLI ACTION FIELDS $(sf sobject describe --sobject QuoteLineItem --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Action|Swap|StartQuantity|Upgrade";"i")) | .name]')"
echo "SWAP FLOWS $(sf data query --use-tooling-api --query "SELECT Definition.DeveloperName, VersionNumber, LastModifiedBy.Name, LastModifiedDate FROM Flow WHERE Status = 'Active' AND (Definition.DeveloperName LIKE '%Swap%' OR Definition.DeveloperName LIKE '%Upgrade%' OR Definition.DeveloperName LIKE '%Downgrade%' OR Definition.DeveloperName LIKE '%Amend%' OR Definition.DeveloperName LIKE '%Tier%')" --target-org target --json | jq -c '[.result.records[] | {n: .Definition.DeveloperName, v: .VersionNumber, by: .LastModifiedBy.Name, d: .LastModifiedDate[0:10]}]')"
echo "FAILED FLOWS $(q "SELECT FlowVersionView.FlowDefinitionView.ApiName, ElementApiName, ErrorMessage, CreatedDate FROM FlowInterviewLog WHERE InterviewStatus = 'Error' AND CreatedDate = LAST_N_DAYS:5 ORDER BY CreatedDate DESC LIMIT 10" 2>&1 | head -c 3000)"
