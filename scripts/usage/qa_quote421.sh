#!/usr/bin/env bash
# Read-only: one QA quote (QN) header and lines - term, pricing term count, prices
QN=${QN:-00000421}
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end)'; }
echo "HEADER $(q "SELECT QuoteNumber, Status, CalculationStatus, LastPricedDate, RLM_TermMonths__c, StartDate, RLM_EndDate__c, Billing_Frequency__c, TotalPrice, Subtotal, OriginalActionType, CreatedBy.Name, CreatedDate, LastModifiedDate FROM Quote WHERE QuoteNumber = '$QN'")"
echo "LINES $(q "SELECT Product2.ProductCode, PricebookEntry.ProductSellingModel.Name, PricebookEntry.ProductSellingModel.SellingModelType, Quantity, BillingFrequency, StartDate, EndDate, SubscriptionTerm, SubscriptionTermUnit, PricingTermCount, RLM_TermMonths__c, ListPrice, UnitPrice, NetUnitPrice, TotalPrice, PeriodBoundary, CreatedDate, LastModifiedDate, LastModifiedBy.Name FROM QuoteLineItem WHERE Quote.QuoteNumber = '$QN' ORDER BY CreatedDate")"
