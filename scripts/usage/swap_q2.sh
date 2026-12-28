#!/usr/bin/env bash
# READ ONLY
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[] | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR: " + .message) end'; }
echo "Q $(q "SELECT QuoteNumber, CreatedBy.Name, CalculationStatus, StartDate, RLM_TermMonths__c FROM Quote WHERE QuoteNumber='00001181'")"
echo "L $(q "SELECT Product2.ProductCode, Quantity, StartDate, EndDate, SubscriptionTerm, PeriodBoundary, NetUnitPrice, TotalPrice, QuoteActionId FROM QuoteLineItem WHERE Quote.QuoteNumber='00001181' AND Product2.ProductCode IN ('MB-ACC','MB-ULT','MB-F-BM') ORDER BY Product2.ProductCode")"
echo "USERS $(q "SELECT Name, Profile.Name FROM User WHERE Name IN ('Jogananda Rao Bhatta','Vinay Prudhvi','Dastagiri Basha Shaik','Deepthi Balla','Madhu Priya Erelli','Pooja Vajramatti')")"
echo "ME $(sf org display --target-org target --json | jq -c '.result.username')"
