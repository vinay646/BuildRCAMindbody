#!/usr/bin/env bash
# CREATES a renewal quote in QA if it succeeds: renews asset AID (default the SFS Test Region Account Accelerate x 8) and reports the result
API="/services/data/v$ORG_API"; AID=${AID:-02ii8000000AuSMAA0}
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end)'; }
R=$(sf api request rest "$API/actions/standard/initiateRenewal" --method POST --body "{\"inputs\":[{\"renewAssetIds\":[\"$AID\"],\"renewOutputType\":\"Quote\"}]}" --target-org target 2>&1)
echo "RENEW $(echo "$R" | jq -c '.[0] | {isSuccess, outputValues, errors}' 2>/dev/null || echo "$R" | head -c 600)"
QID=$(echo "$R" | jq -r '.[0].outputValues.renewRecordId // empty' 2>/dev/null); sleep 60
[ -n "$QID" ] && echo "QUOTE $(q "SELECT QuoteNumber, CalculationStatus, RLM_TermMonths__c, StartDate, LineItemCount, OpportunityId FROM Quote WHERE Id = '$QID'")" && echo "LINES $(q "SELECT Product2.Name, StartDate, EndDate, SubscriptionTerm, SubscriptionTermUnit, PricingTermCount, NetUnitPrice FROM QuoteLineItem WHERE QuoteId = '$QID'" | cut -c1-1500)"
echo "ERRORS $(q "SELECT ErrorLogNumber, Category, ErrorMessage FROM RevenueTransactionErrorLog WHERE CreatedDate = TODAY ORDER BY CreatedDate DESC LIMIT 3" | cut -c1-1500)"
echo "ASYNC $(q "SELECT AsyncOperationNumber, JobType, Status, Response FROM AsyncOperationTracker WHERE CreatedDate = TODAY ORDER BY CreatedDate DESC LIMIT 2" | cut -c1-800)"
