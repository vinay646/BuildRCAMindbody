#!/usr/bin/env bash
# CHANGES QA (test opportunity 006i8000003UMqzAAG): reprice quote, Closed Won with a Win Reason, print errors; then check orders
OPP=${OPP:-006i8000003UMqzAAG}; QUOTE=${QUOTE:-0Q0i8000000COL7CAO}
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
VALS=$(sf api request rest "$API/sobjects/Opportunity/describe" --target-org target 2>/dev/null | jq -c '[.fields[] | select(.name=="Win_Reason__c") | .picklistValues[] | select(.active) | .value]'); echo "WIN VALUES $VALS"
sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"graph\":{\"graphId\":\"rp\",\"records\":[{\"referenceId\":\"q1\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$QUOTE\"}}}]}}" --target-org target >/dev/null 2>&1
sleep 8
for V in $(echo "$VALS" | jq -r '.[] | @base64'); do
  WV=$(echo $V | base64 -d)
  OUT=$(sf api request rest "$API/sobjects/Opportunity/$OPP" --method PATCH --body "$(jq -nc --arg w "$WV" '{StageName:"Closed Won", Win_Reason__c:$w}')" --target-org target 2>&1 | tr -d '\n' | head -c 1200)
  echo "WON [$WV] ${OUT:-ok}"
  echo "$OUT" | grep -q "restricted picklist" || break
done
sleep 120
echo "OPP $(q "SELECT StageName, Win_Reason__c, Created_Order__r.OrderNumber, Order_Creation_Status__c, Order_Creation_Error__c FROM Opportunity WHERE Id='$OPP'")"
echo "ORDERS $(q "SELECT OrderNumber, Status, Account.Name, Billing_Account__r.Name, BillToContact.Name, ShippingStreet, EffectiveDate, (SELECT Name FROM OrderItemGroups) FROM Order WHERE QuoteId='$QUOTE' ORDER BY OrderNumber")"
