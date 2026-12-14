#!/usr/bin/env bash
# CHANGES QA (test data only: Groups Test Uptown address -> New York; test order 00000393): recalc tax on the order from its shipping address
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1 | tr -d '\n' | head -c 600; }
./scripts/run-apex.sh scripts/usage/apex/tax_enum_probe.apex "tax enum" 2>&1 | head -5 | sed 's/^/APEX /'
NY='"Street":"20 Uptown Ave","City":"New York","State":"New York","PostalCode":"10001","Country":"United States"'
echo "CPA $(rest PATCH /sobjects/ContactPointAddress/8lWi80000002MfZEAU "{$NY}")"
echo "ACCT $(rest PATCH /sobjects/Account/001i800000DObOlAAL '{"ShippingStreet":"20 Uptown Ave","ShippingCity":"New York","ShippingState":"New York","ShippingPostalCode":"10001","ShippingCountry":"United States"}')"
O=$(q "SELECT Id FROM Order WHERE OrderNumber='00000393'" | jq -r '.[0].Id')
echo "BEFORE $(q "SELECT OrderNumber, Status, ShippingState, BillingState, TotalAmount, TotalTaxAmount FROM Order WHERE Id='$O'")"
echo "SHIP $(rest PATCH /sobjects/Order/$O '{"ShippingStreet":"20 Uptown Ave","ShippingCity":"New York","ShippingState":"New York","ShippingPostalCode":"10001","ShippingCountry":"United States"}')"
echo "PST $(rest POST /connect/rev/sales-transaction/actions/place "{\"pricingPref\":\"Skip\",\"taxPref\":\"Force\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"graph\":{\"graphId\":\"tx\",\"records\":[{\"referenceId\":\"o1\",\"record\":{\"attributes\":{\"type\":\"Order\",\"method\":\"PATCH\",\"id\":\"$O\"}}}]}}")"
sleep 8
echo "AFTER $(q "SELECT OrderNumber, ShippingState, TotalAmount, TotalTaxAmount FROM Order WHERE Id='$O'")"
echo "LINES $(q "SELECT Product2.ProductCode, TotalLineAmount, TotalTaxAmount FROM OrderItem WHERE OrderId='$O' AND TotalLineAmount > 0")"
echo "TAXLINES $(q "SELECT OrderItem.Product2.ProductCode, Amount, Rate, Name FROM OrderItemTaxLineItem WHERE OrderItem.OrderId='$O' LIMIT 5" 2>/dev/null)"
