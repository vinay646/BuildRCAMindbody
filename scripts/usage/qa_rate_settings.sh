#!/usr/bin/env bash
# Read-only: settings and data that decide whether usage rates are added to quote lines automatically
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
W=$(mktemp -d); cd "$W"; sf project generate --name s >/dev/null 2>&1; cd s
for s in RevenueManagement UsageManagement RateManagement IndustriesPricing Billing RevenueTransactionManagement; do
  sf project retrieve start --metadata "Settings:$s" --target-org target >/dev/null 2>&1
done
for f in $(find force-app -name '*.settings-meta.xml'); do echo "-- $(basename $f)"; sed -e 's/^ *//' "$f" | grep -i -E "rate|usage|negot|pricing" | tr '\n' ' '; echo; done
echo "OIRCE $(q "SELECT OrderItem.Order.OrderNumber, OrderItem.Product2.ProductCode, RateCardEntryId, CreatedDate FROM OrderItemRateCardEntry")"
echo "PRODUCTS $(q "SELECT ProductCode, UsageModelType, IsActive FROM Product2 WHERE ProductCode IN ('MB-SMS','MB-PAY','MB-MKT')")"
echo "QUOTE PB $(q "SELECT Name, Pricebook2.Name FROM Quote WHERE AccountId='001i800000D2HgQAAV' ORDER BY CreatedDate DESC LIMIT 3")"
echo "PBRC $(q "SELECT PriceBook.Name, RateCard.Name, RateCardType FROM PriceBookRateCard WHERE RateCard.Name LIKE 'Mindbody%'")"
