#!/usr/bin/env bash
# Read-only: pricing state of the option A test quotes and any errors for them
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end)'; }
for n in 00000398 00000399; do
  echo "$n $(q "SELECT QuoteNumber, CalculationStatus, LastPricedDate, RLM_TermMonths__c, TotalPrice FROM Quote WHERE QuoteNumber = '$n'") LINES $(q "SELECT SubscriptionTerm, PricingTermCount, NetUnitPrice, TotalPrice, LegalEntityId, BillingTreatmentId FROM QuoteLineItem WHERE Quote.QuoteNumber = '$n'")"
done
echo "ERRORS $(q "SELECT ErrorLogNumber, Category, PrimaryRecordId, ErrorMessage, CreatedDate FROM RevenueTransactionErrorLog WHERE CreatedDate = TODAY AND PrimaryRecordId IN (SELECT Id FROM Quote WHERE QuoteNumber IN ('00000398','00000399'))" | cut -c1-1500)"
echo "JOBS $(q "SELECT ApexClass.Name, Status, ExtendedStatus, CreatedDate FROM AsyncApexJob WHERE CreatedDate = TODAY AND ApexClass.Name LIKE '%Reprice%' ORDER BY CreatedDate DESC LIMIT 5" | cut -c1-1200)"
