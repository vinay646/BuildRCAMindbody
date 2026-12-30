#!/usr/bin/env bash
# READ ONLY
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[] | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR: " + .message) end'; }
echo "RATES $(q "SELECT Country, State, Rate, Customer_Type__c, TaxCode, LastModifiedBy.Name, LastModifiedDate FROM TaxRate ORDER BY Country, State LIMIT 40" | head -c 4000)"
echo "QUOTES WITH TYPE $(q "SELECT QuoteNumber, Customer_Type__c, ShippingState, TotalTaxAmount__std FROM Quote WHERE Customer_Type__c != null LIMIT 5" | head -c 1000)"
