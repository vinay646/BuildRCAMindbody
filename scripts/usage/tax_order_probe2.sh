#!/usr/bin/env bash
# CHANGES QA (test order 00000393 only, shipping already New York): reprice the order with default tax, compare tax rate
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1 | tr -d '\n' | head -c 600; }
O=$(q "SELECT Id FROM Order WHERE OrderNumber='00000393'" | jq -r '.[0].Id')
for P in Skip Force; do
  echo "PST pricing=$P $(rest POST /connect/rev/sales-transaction/actions/place "{\"pricingPref\":\"$P\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"graph\":{\"graphId\":\"tx\",\"records\":[{\"referenceId\":\"o1\",\"record\":{\"attributes\":{\"type\":\"Order\",\"method\":\"PATCH\",\"id\":\"$O\"}}}]}}")"
  sleep 8
  echo "AFTER $P $(q "SELECT OrderNumber, ShippingState, TotalAmount, TotalTaxAmount, CalculationStatus FROM Order WHERE Id='$O'") $(q "SELECT Amount, Rate, Name FROM OrderItemTaxLineItem WHERE OrderItem.OrderId='$O' LIMIT 2")"
done
echo "NY RATE $(q "SELECT Country, State, City, ZipCode, Rate, LegalEntity.Name FROM TaxRate WHERE State IN ('New York','NY','Texas','TX') LIMIT 6" 2>/dev/null)"
