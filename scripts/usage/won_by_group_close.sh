#!/usr/bin/env bash
# CHANGES QA (test opportunity 006i8000003UMqzAAG): try Closed Won, print every validation error; then check orders
OPP=${OPP:-006i8000003UMqzAAG}; QUOTE=${QUOTE:-0Q0i8000000COL7CAO}
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
API="/services/data/v$ORG_API"
WF=$(sf sobject describe --sobject Opportunity --target-org target --json | jq -r '[.result.fields[] | select(.label|test("Win Reason";"i"))][0] | .name'); WV=$(sf sobject describe --sobject Opportunity --target-org target --json | jq -r --arg f "$WF" '[.result.fields[] | select(.name==$f) | .picklistValues[] | select(.active) | .value][0]')
echo "WINREASON $WF=$WV $(sf data update record --sobject Opportunity --record-id $OPP --values "$WF='$WV'" --target-org target --json | jq -c '{status, message}')"
echo "REPRICE $(sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"graph\":{\"graphId\":\"rp\",\"records\":[{\"referenceId\":\"q1\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$QUOTE\"}}}]}}" --target-org target 2>&1 | tr -d '\n' | head -c 300)"
sleep 10
echo "QSTATE $(q "SELECT Status, CalculationStatus FROM Quote WHERE Id='$QUOTE'")"
echo "WON $(sf data update record --sobject Opportunity --record-id $OPP --values "StageName='Closed Won'" --target-org target --json | jq -c '{status, errs: [(.data // [])[]? | .message // .], m: .message}' | head -c 3000)"
sleep 120
echo "OPP $(q "SELECT StageName, Created_Order__r.OrderNumber, Order_Creation_Status__c, Order_Creation_Error__c FROM Opportunity WHERE Id='$OPP'")"
echo "ORDERS $(q "SELECT OrderNumber, Status, Account.Name, Billing_Account__r.Name, BillToContact.Name, ShippingStreet, EffectiveDate, (SELECT Name FROM OrderItemGroups) FROM Order WHERE QuoteId='$QUOTE' ORDER BY OrderNumber")"
