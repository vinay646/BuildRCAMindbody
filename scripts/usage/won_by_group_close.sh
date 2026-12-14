#!/usr/bin/env bash
# CHANGES QA (test opportunity 006i8000003UMqzAAG): try Closed Won, print every validation error; then check orders
OPP=${OPP:-006i8000003UMqzAAG}; QUOTE=${QUOTE:-0Q0i8000000COL7CAO}
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "WON $(sf data update record --sobject Opportunity --record-id $OPP --values "StageName='Closed Won'" --target-org target --json | jq -c '{status, errs: [(.data // [])[]? | .message // .], m: .message}' | head -c 3000)"
sleep 120
echo "OPP $(q "SELECT StageName, Created_Order__r.OrderNumber, Order_Creation_Status__c, Order_Creation_Error__c FROM Opportunity WHERE Id='$OPP'")"
echo "ORDERS $(q "SELECT OrderNumber, Status, Account.Name, Billing_Account__r.Name, BillToContact.Name, ShippingStreet, EffectiveDate, (SELECT Name FROM OrderItemGroups) FROM Order WHERE QuoteId='$QUOTE' ORDER BY OrderNumber")"
