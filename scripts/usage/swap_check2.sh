#!/usr/bin/env bash
# READ ONLY: order lines behind Groups Test Corp 12120545 Accelerate x4, vs a swap that worked
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "SRC OI $(q "SELECT Id, Order.OrderNumber, Order.Status, Order.Type, Product2.ProductCode, Quantity, ServiceDate, EndDate, SubscriptionTerm, SubscriptionTermUnit, PricingTermUnit, PeriodBoundary, ProductSellingModelId, QuoteLineItem.Quote.QuoteNumber, QuoteLineItem.Quote.Status FROM OrderItem WHERE Id IN ('802i8000004FboCAAS','802i8000004GJpFAAW')")"
echo "CHILD OI $(q "SELECT Order.OrderNumber, Product2.ProductCode, Quantity, ServiceDate, EndDate, SubscriptionTerm, SubscriptionTermUnit, PeriodBoundary FROM OrderItem WHERE Order.Id IN (SELECT OrderId FROM OrderItem WHERE Id='802i8000004GJpFAAW')")"
echo "CHILD SOURCES $(q "SELECT AssetAction.Asset.Product2.ProductCode, ReferenceEntityItemId, StartDate, EndDate, Quantity, ProductSellingModel.Name FROM AssetActionSource WHERE AssetAction.Asset.RootAssetId='02ii8000000GlXdAAK' AND AssetAction.Asset.ParentId != null")"
echo "WORKED SWAP SRC $(q "SELECT Name, Product2.ProductCode, CurrentQuantity FROM Asset WHERE Account.Name='SilverStone Fitness Club' AND ParentId=null")"
echo "WORKED SOURCES $(q "SELECT AssetAction.Asset.Product2.ProductCode, AssetAction.Category, StartDate, EndDate, Quantity FROM AssetActionSource WHERE AssetAction.Asset.Account.Name='SilverStone Fitness Club' AND AssetAction.Asset.ParentId=null")"
echo "ACTION CATS $(q "SELECT Category, ActionDate, QuantityChange, Asset.Product2.ProductCode FROM AssetAction WHERE AssetId='02ii8000000GlXdAAK'")"
