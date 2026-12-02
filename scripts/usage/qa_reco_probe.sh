#!/usr/bin/env bash
# Read-only: configuration-rule recommendations vs order creation in QA
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end) else .message end'; }
echo "RULES $(q "SELECT Name, RuleType, Status, Scope, RuleSubType FROM ProductConfigurationRule" | cut -c1-1500)"
echo "QUOTES $(q "SELECT QuoteNumber, Status, ValidationResult, CalculationStatus, Opportunity.StageName, Opportunity.Order_Creation_Error__c FROM Quote WHERE Id IN (SELECT PrimaryRecordId FROM RevenueTransactionErrorLog WHERE Category = 'ConfiguratorAPI' AND CreatedDate = LAST_N_DAYS:3) ORDER BY CreatedDate DESC LIMIT 6" | cut -c1-2500)"
echo "ORDER ERRORS $(q "SELECT Name, Order_Creation_Error__c FROM Opportunity WHERE Order_Creation_Status__c = 'Failed' ORDER BY LastModifiedDate DESC LIMIT 4" | cut -c1-1500)"
