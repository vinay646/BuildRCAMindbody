#!/usr/bin/env bash
# Read-only: compare the rate cards and the old (working) vs new SMS rate card entry
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
echo "RATE CARDS $(q "SELECT FIELDS(STANDARD) FROM RateCard" | jq -c '[.[] | with_entries(select(.value != null and (.key|test("System|IsDeleted|LastViewed|LastReferenced|OwnerId|CreatedById")|not)))]')"
for id in 1CJi80000001R4bGAE 1CJi80000001UgnGAE; do
  echo "RCE $id $(sf api request rest "$API/sobjects/RateCardEntry/$id" --target-org target 2>/dev/null | jq -c 'with_entries(select(.value != null and (.key|test("attributes|System|LastViewed|LastReferenced")|not)))')"
done
echo "ALL MB RCE $(q "SELECT Id, RateCard.Name, Product.ProductCode, Status, CreatedDate, LastModifiedDate, LastModifiedBy.Name FROM RateCardEntry ORDER BY LastModifiedDate DESC LIMIT 12")"
echo "ORDER 332 LINES $(q "SELECT Product2.ProductCode, PricebookEntry.Pricebook2.Name, UnitPrice, CreatedDate FROM OrderItem WHERE Order.OrderNumber='00000332'")"
