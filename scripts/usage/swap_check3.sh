#!/usr/bin/env bash
# READ ONLY
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[] | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR: " + .message) end'; }
echo "SRC OI $(q "SELECT Id, Order.OrderNumber, Order.Status, Product2.ProductCode, Quantity, ServiceDate, EndDate, SubscriptionTerm, SubscriptionTermUnit, PeriodBoundary, QuoteLineItemId FROM OrderItem WHERE Id IN ('802i8000004FboCAAS','802i8000004GJpFAAW')")"
echo "ALL OI ON ACCT $(q "SELECT Order.OrderNumber, Order.Status, Product2.ProductCode, Quantity, ServiceDate, EndDate, SubscriptionTerm FROM OrderItem WHERE Order.Account.Name='Groups Test Corp 12120545' AND Product2.ProductCode='MB-ACC'")"
echo "ACTIONS $(q "SELECT Category, ActionDate, QuantityChange FROM AssetAction WHERE AssetId='02ii8000000GlXdAAK'")"
echo "WORKED $(q "SELECT AssetAction.Asset.Product2.ProductCode, AssetAction.Category, StartDate, EndDate, Quantity FROM AssetActionSource WHERE AssetAction.Asset.Account.Name='SilverStone Fitness Club' AND AssetAction.Asset.ParentId=null")"
