#!/usr/bin/env bash
# Read-only: which objects carry NetUnitRateUom, and their values on the 8 usage assets
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" --target-org target 2>/dev/null; }
for o in AssetRateCardEntry AssetRateAdjustment OrderItemRateCardEntry QuoteLineRateCardEntry Asset OrderItem; do
  echo "$o: $(rest GET /sobjects/$o/describe | jq -c '[.fields[]? | select(.name|test("Uom|UnitOfMeasure|NetUnitRate|Rate";"i")) | .name]')"
done
IDS="'02ii8000000BrtpAAC','02ii8000000BvRBAA0','02ii8000000BvW1AAK','02ii8000000CsCkAAK','02ii8000000CukqAAC','02ii8000000DhdWAAS','02ii8000000EOorAAG','02ii8000000EPMjAAO'"
echo "ARCE $(q "SELECT FIELDS(STANDARD) FROM AssetRateCardEntry WHERE AssetId IN ($IDS) LIMIT 50" | jq -c '[.[] | with_entries(select(.value != null and (.key|test("Created|LastModified|System|IsDeleted|Currency")|not)))]')"
echo "ARA $(q "SELECT FIELDS(STANDARD) FROM AssetRateAdjustment LIMIT 50" | jq -c '[.[] | with_entries(select(.value != null and (.key|test("Created|LastModified|System|IsDeleted|Currency")|not)))]')"
echo "UOM $(q "SELECT Id, Name, UnitCode, Status FROM UnitOfMeasure")"
echo "MB RATES $(q "SELECT Id, RateCard.Name, Product.ProductCode, UsageResource.Code, RateUnitOfMeasureId, RateUnitOfMeasure.Name, DefaultUnitOfMeasureId, Status FROM RateCardEntry WHERE Product.ProductCode IN ('MB-SMS','MB-PAY','MB-MKT')")"
