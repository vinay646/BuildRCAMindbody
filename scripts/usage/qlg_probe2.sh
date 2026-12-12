#!/usr/bin/env bash
# Read-only: how existing quote line groups carried through order, asset, billing, amendment, renewal
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .result then [.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR " + (.message|tostring|.[0:200])) end'; }
for o in QuoteLineGroup OrderItemGroup; do echo "FIELDS $o $(sf api request rest "$API/sobjects/$o/describe" --target-org target 2>&1 | jq -c '[.fields[]? | .name] // .' | head -c 1500)"; done
echo "OI GROUP FIELD $(sf api request rest "$API/sobjects/OrderItem/describe" --target-org target 2>/dev/null | jq -c '[.fields[] | select(.name|test("Group";"i")) | .name]')"
echo "ASSET GROUP/ADDR FIELDS $(sf api request rest "$API/sobjects/Asset/describe" --target-org target 2>/dev/null | jq -c '[.fields[] | select(.name|test("Group|Street|City|Location|Account";"i")) | .name]')"
echo "OIG $(q "SELECT FIELDS(STANDARD) FROM OrderItemGroup LIMIT 5" | jq -c 'if type=="array" then [.[] | with_entries(select(.value != null and (.key|test("System|LastViewed|LastReferenced|IsDeleted|CreatedById|LastModifiedById|CurrencyIsoCode")|not)))] else . end')"
echo "QLG QUOTES $(q "SELECT Quote.Name, Quote.Status, Quote.Opportunity.Type, QuoteId, Name, SortOrder, IsRamped, SegmentType FROM QuoteLineGroup ORDER BY CreatedDate DESC LIMIT 10" | jq -c 'if type=="array" then [.[] | [.Quote.Name, .Quote.Status, .Quote.Opportunity.Type, .QuoteId, .Name, .IsRamped, .SegmentType]] else . end')"
for O in $(q "SELECT OrderId FROM OrderItemGroup LIMIT 5" | jq -r '.[]?.OrderId' | sort -u); do
  echo "-- order $O $(q "SELECT OrderNumber, Status, Type, ContractId, QuoteId FROM Order WHERE Id='$O'")"
  echo "   ITEMS $(q "SELECT Product2.ProductCode, Quantity, OrderItemGroupId, OrderItemGroup.Name FROM OrderItem WHERE OrderId='$O'" | head -c 900)"
  echo "   ASSETS $(q "SELECT Name, Product2.ProductCode, Quantity FROM Asset WHERE Id IN (SELECT AssetId FROM AssetActionSource WHERE ReferenceEntityItem.OrderId='$O')" 2>&1 | head -c 600)"
  echo "   BS $(q "SELECT BillingScheduleNumber, ReferenceEntityItemId, GroupingKey, InvoiceGroupType FROM BillingSchedule WHERE ReferenceEntityId='$O'" | head -c 600)"
  echo "   INV LINES $(q "SELECT Invoice.DocumentNumber, Product2.Name, GroupReferenceEntityItemId, ShippingAddressId FROM InvoiceLine WHERE ReferenceEntityItemId IN (SELECT Id FROM OrderItem WHERE OrderId='$O')" | head -c 600)"
done
