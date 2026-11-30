#!/usr/bin/env bash
# Read-only: follow-up on the MR-118 T4 / MR-119 T3 results
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] else .message end'; }
echo "ARR FIELDS $(for o in Quote QuoteLineItem Opportunity; do sf sobject describe --sobject $o --target-org target --json | jq -c --arg o $o '[.result.fields[] | select(.name|test("^(ARR|MRR)__c$")) | {o:$o, n:.name, t:.type, f:(.calculatedFormula // "" | .[0:200])}]'; done)"
echo "Q2 $(q "SELECT QuoteNumber, RLM_TermMonths__c, ARR__c, MRR__c, TotalPrice FROM Quote WHERE QuoteNumber = '00000319'")"
echo "Q2 LINES $(q "SELECT SubscriptionTerm, StartDate, EndDate, ARR__c, MRR__c, TotalPrice, OpportunityLineItemId FROM QuoteLineItem WHERE Quote.QuoteNumber = '00000319'")"
echo "REAL QUOTE ARR $(q "SELECT QuoteNumber, ARR__c, MRR__c FROM Quote WHERE ARR__c != null ORDER BY CreatedDate DESC LIMIT 2")"
echo "T3 $(q "SELECT StageName, Created_Order__c, Order_Creation_Status__c FROM Opportunity WHERE Id = '006i8000002zxlBAAQ'") orders $(q "SELECT OrderNumber, Status FROM Order WHERE OpportunityId IN ('006i8000002zxlBAAQ','006i8000002ztkoAAA')")"
echo "PRESENTED RULE $(sf data query --use-tooling-api --query "SELECT ValidationName, Active, Metadata FROM ValidationRule WHERE ValidationName = 'Require_Presented_Quote'" --target-org target --json | jq -c '[.result.records[] | {Active, f: .Metadata.errorConditionFormula}]')"
