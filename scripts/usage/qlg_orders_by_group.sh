#!/usr/bin/env bash
# CHANGES QA (test quote 0Q0i8000000CNQfCAO, Groups Test Corp): createOrdersFromQuote CreateOrderByGroup; inspect orders at once and later
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
QUOTE=0Q0i8000000CNQfCAO
echo "LINES $(q "SELECT COUNT(Id) n, MIN(NetUnitPrice) p FROM QuoteLineItem WHERE QuoteId='$QUOTE'")"
echo "CALL $(sf api request rest "$API/actions/standard/createOrdersFromQuote" --method POST --body "{\"inputs\":[{\"quoteId\":\"$QUOTE\",\"orderCreationMethod\":\"CreateOrderByGroup\"}]}" --target-org target 2>&1 | tr -d '\n' | head -c 800)"
OF=$(sf sobject describe --sobject Order --target-org target --json | jq -r '[.result.fields[] | select(.type!="address" and .type!="location") | .name] | join(",")')
show() { echo "ORDERS_$1 $(sf data query --query "SELECT $OF FROM Order WHERE QuoteId='$QUOTE'" --target-org target --json | jq -c '[.result.records[] | del(.attributes) | with_entries(select(.value != null and .value != false and .value != 0))]' | head -c 3500)"; }
sleep 3; show NOW
sleep 90; show LATER
echo "OIG $(q "SELECT Order.OrderNumber, Name, SortOrder, Location_Account__r.Name, CreatedDate FROM OrderItemGroup WHERE Order.QuoteId='$QUOTE'")"
echo "OI $(q "SELECT Order.OrderNumber, Product2.ProductCode, OrderItemGroup.Name, QuoteLineItem.QuoteLineGroupId, Location_Account__r.Name, CreatedDate FROM OrderItem WHERE Order.QuoteId='$QUOTE' AND Product2.ProductCode IN ('MB-STR','MB-ACC')")"
