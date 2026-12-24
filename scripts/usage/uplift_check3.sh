#!/usr/bin/env bash
# READ ONLY: price revision policies and how many new-business lines got the test policy
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "POLICIES $(q "SELECT Id, Name, PolicyType, Formula, EffectiveFrom, EffectiveTo, Region, CreatedBy.Name, CreatedDate FROM PriceRevisionPolicy")"
echo "NEW BIZ LINES WITH POLICY $(q "SELECT COUNT(Id) n FROM QuoteLineItem WHERE PriceRevisionPolicyId != null AND Quote.OriginalActionType = null AND CreatedDate = LAST_N_DAYS:3")"
echo "RENEW LINES WITH POLICY $(q "SELECT COUNT(Id) n FROM QuoteLineItem WHERE PriceRevisionPolicyId != null AND Quote.OriginalActionType = 'Renew'")"
echo "QUOTE UPLIFT FIELD $(sf sobject describe --sobject Quote --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Uplift";"i")) | {n:.name, f:(.calculatedFormula // "")}]')"
echo "1115 $(q "SELECT QuoteNumber, Renewal_Uplift_Percent__c, Status FROM Quote WHERE QuoteNumber IN ('00001115','00001111')")"
echo "ADJ 1115 $(q "SELECT QuoteLineItem.Product2.ProductCode, AdjustmentSource, AdjustmentType, AdjustmentValue, AdjustmentAmountScope, AppliedAdjustmentAmount FROM QuoteLinePriceAdjustment WHERE QuoteLineItem.Quote.QuoteNumber IN ('00001115','00001111') AND QuoteLineItem.Product2.ProductCode='MB-ACC'")"
