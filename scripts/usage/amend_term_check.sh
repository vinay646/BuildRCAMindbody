#!/usr/bin/env bash
# READ ONLY: why Amend on Groups Test Corp 12120545 Accelerate (qty 4) says "Specify either the end date or Subscription Term"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
ACC=$(q "SELECT Id FROM Account WHERE Name = 'Groups Test Corp 12120545'" | jq -r '.[0].Id'); echo "ACC $ACC"
ROOT=$(q "SELECT Id FROM Asset WHERE AccountId='$ACC' AND Product2.ProductCode='MB-ACC' AND CurrentQuantity=4 LIMIT 1" | jq -r '.[0].Id'); echo "ROOT $ROOT"
echo "TREE $(q "SELECT Id, Name, Product2.ProductCode, Product2.Name, ParentId, RootAssetId, CurrentQuantity, LifecycleStartDate, LifecycleEndDate, RenewalTerm, RenewalTermUnit, DoesAutomaticallyRenew FROM Asset WHERE RootAssetId='$ROOT' OR Id='$ROOT'")"
echo "PSM ON ASSETS $(q "SELECT Asset.Product2.ProductCode, ProductSellingModel.Name, ProductSellingModel.SellingModelType, ProductSellingModel.PricingTerm, ProductSellingModel.PricingTermUnit FROM AssetStatePeriod WHERE Asset.RootAssetId='$ROOT' LIMIT 1" 2>&1 | head -c 300)"
echo "PERIODS $(q "SELECT Asset.Product2.ProductCode, StartDate, EndDate, Quantity, Amount, Mrr FROM AssetStatePeriod WHERE Asset.RootAssetId='$ROOT' ORDER BY Asset.Product2.ProductCode, StartDate")"
echo "ACTIONS $(q "SELECT Asset.Product2.ProductCode, Category, ActionDate, QuantityChange, Amount, (SELECT ReferenceEntityItemId FROM AssetActionSources) FROM AssetAction WHERE Asset.RootAssetId='$ROOT' ORDER BY ActionDate")"
OIS=$(q "SELECT ReferenceEntityItemId FROM AssetActionSource WHERE AssetAction.Asset.RootAssetId='$ROOT'" | jq -r '[.[].ReferenceEntityItemId | select(startswith("802"))] | map("'"'"'"+.+"'"'"'") | join(",")')
[ -n "$OIS" ] && echo "ORDER ITEMS $(q "SELECT Order.OrderNumber, Order.Status, Product2.ProductCode, Quantity, ServiceDate, EndDate, SubscriptionTerm, SubscriptionTermUnit, PeriodBoundary, ProductSellingModel.Name, ProductSellingModel.SellingModelType, QuoteLineItem.Quote.QuoteNumber, OrderItemGroupId FROM OrderItem WHERE Id IN ($OIS)")"
echo "OTHER ACCELERATE (works?) $(q "SELECT Product2.ProductCode, CurrentQuantity, LifecycleStartDate, LifecycleEndDate, RenewalTerm, (SELECT StartDate, EndDate FROM AssetStatePeriods) FROM Asset WHERE AccountId='$ACC' AND ParentId = null AND Product2.ProductCode IN ('MB-ACC','MB-ULT')")"
echo "RTEL $(q "SELECT Name, PrimaryRecordId, ErrorMessage, CreatedDate, CreatedBy.Name FROM RevenueTransactionErrorLog WHERE CreatedDate = LAST_N_DAYS:3 ORDER BY CreatedDate DESC LIMIT 8")"
