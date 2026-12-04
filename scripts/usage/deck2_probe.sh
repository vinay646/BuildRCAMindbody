#!/usr/bin/env bash
# Read-only: discount tiers (USD, Accelerate) and quotes with each pricing effect
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
echo "TIERS $(q "SELECT PriceAdjustmentSchedule.Name s, LowerBound, UpperBound, AdjustmentType, AdjustmentValue FROM PriceAdjustmentTier WHERE CurrencyIsoCode = 'USD' AND Product2.ProductCode = 'MB-ACC' ORDER BY PriceAdjustmentSchedule.Name, LowerBound")"
echo "TIERS_ANY $(q "SELECT PriceAdjustmentSchedule.Name s, Product2.ProductCode p, LowerBound, UpperBound, AdjustmentType, AdjustmentValue FROM PriceAdjustmentTier WHERE CurrencyIsoCode = 'USD' ORDER BY PriceAdjustmentSchedule.Name, LowerBound LIMIT 40")"
echo "TERM36 $(q "SELECT QuoteId, Quote.QuoteNumber, Quote.CurrencyIsoCode, Quote.RLM_TermMonths__c, Quote.Billing_Frequency__c, Quote.Location_count__c, Product2.Name, UnitPrice, NetUnitPrice, Discount FROM QuoteLineItem WHERE Quote.RLM_TermMonths__c = 36 AND UnitPrice > 0 AND Quote.CurrencyIsoCode = 'USD' ORDER BY LastModifiedDate DESC LIMIT 5")"
echo "Q451 $(q "SELECT QuoteNumber, CurrencyIsoCode, RLM_TermMonths__c, Billing_Frequency__c, Location_count__c, Status FROM Quote WHERE QuoteNumber IN ('00000451','00000288','00000523','00000135','00000486')")"
echo "L288 $(q "SELECT Quote.QuoteNumber, Product2.Name, UnitPrice, NetUnitPrice, Discount, TotalPrice FROM QuoteLineItem WHERE Quote.QuoteNumber IN ('00000288','00000523','00000451','00000135') AND UnitPrice > 0")"
echo "APPROVALS $(q "SELECT Name, Status__c FROM ApprovalSubmission LIMIT 3" 2>/dev/null) $(q "SELECT Id, ApprovalSubmission.Name, Status FROM ApprovalWorkItem LIMIT 3" 2>/dev/null)"
