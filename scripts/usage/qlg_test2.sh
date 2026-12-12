#!/usr/bin/env bash
# CHANGES QA (test data): reprice location-group quote, then order -> activate -> check location on OIG/OI/BS/assets
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1; }
QUOTE=${QUOTE:-0Q0i8000000Bd65CAC}; R=001i800000DPZcbAAH
echo "== reprice $QUOTE"
echo "ADIDAS LINES $(q "SELECT Product2.ProductCode, QuoteLineGroup.Name, Location_Account__r.Name, CreatedBy.Name FROM QuoteLineItem WHERE QuoteId='0Q0i8000000BcpxCAC' AND Location_Account__c != null LIMIT 3")"
echo "FIELD $(q "SELECT DeveloperName, CreatedDate, CreatedBy.Name FROM CustomField WHERE DeveloperName='Location_Account' AND TableEnumOrId='QuoteLineItem'" 2>/dev/null || true)"
echo "QTERM $(rest PATCH /sobjects/Quote/$QUOTE '{"RLM_TermMonths__c":12}' | tr -d '\n' | head -c 300)"
for LI in $(q "SELECT Id FROM QuoteLineItem WHERE QuoteId='$QUOTE' AND SubscriptionTerm = null" | jq -r '.[].Id'); do echo "TERM $LI $(rest PATCH /sobjects/QuoteLineItem/$LI '{"SubscriptionTerm":12}' | tr -d '\n' | head -c 300)"; done
echo "PRICE $(rest POST /connect/rev/sales-transaction/actions/place "{\"pricingPref\":\"Force\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"rp\",\"records\":[{\"referenceId\":\"q1\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$QUOTE\"}}}]}}" | tr -d '\n' | head -c 900)"
sleep 5
echo "LINES $(q "SELECT Product2.ProductCode, Location_Account__r.Name, UnitPrice, NetUnitPrice, TotalLineAmount, NetTotalPrice, PricingTermCount FROM QuoteLineItem WHERE QuoteId='$QUOTE'")"
OK=$(q "SELECT COUNT(Id) n FROM QuoteLineItem WHERE QuoteId='$QUOTE' AND NetUnitPrice = null" | jq -r '.[0].n'); [ "$OK" != "0" ] && { echo "STOP: lines not priced"; exit 0; }
echo "ORDER $(rest POST /actions/standard/createOrderFromQuote "{\"inputs\":[{\"quoteRecordId\":\"$QUOTE\"}]}" | tr -d '\n' | head -c 400)"
sleep 15
O=$(q "SELECT Id FROM Order WHERE QuoteId='$QUOTE' ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].Id'); echo "order=$O"
sf data update record --sobject Order --record-id $O --values "Billing_Account__c=$R" --target-org target --json | jq -c '{status, message}'
sf data update record --sobject Order --record-id $O --values "Status=Activated" --target-org target --json | jq -c '{status, message, data: (.data // null)}' | head -c 1500; echo
sleep 150
echo "ORD $(q "SELECT OrderNumber, Status FROM Order WHERE Id='$O'")"
echo "OIG $(q "SELECT Name, Location_Account__r.Name, Ship_To_Address__c FROM OrderItemGroup WHERE OrderId='$O'")"
echo "OI $(q "SELECT Product2.ProductCode, OrderItemGroup.Name, Location_Account__r.Name, TotalLineAmount FROM OrderItem WHERE OrderId='$O'")"
echo "BS $(q "SELECT BillingScheduleNumber, Location_Account__r.Name, Status, ReferenceEntityItemId FROM BillingSchedule WHERE ReferenceEntityId='$O'")"
echo "ASSETS $(q "SELECT Name, Product2.ProductCode, Location_Account__r.Name, Street, City, PostalCode FROM Asset WHERE AccountId='$R' AND CreatedDate = TODAY")"
echo "ROOT LOCATION COUNT $(q "SELECT Name, Location_count__c FROM Account WHERE Id='$R'" 2>/dev/null)"
