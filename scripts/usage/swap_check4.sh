#!/usr/bin/env bash
# READ ONLY: Ultimate vs Accelerate price book entries / selling models for the swap
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[] | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR: " + .message) end'; }
echo "ACCTS $(q "SELECT Name, CurrencyIsoCode, Account_Level__c, BillingCountry, ShippingCountry FROM Account WHERE Name IN ('Groups Test Corp 12120545','SilverStone Fitness Club')")"
echo "ORDER PB $(q "SELECT OrderNumber, Pricebook2.Name, CurrencyIsoCode FROM Order WHERE OrderNumber IN ('00000411','00000412')")"
echo "SILVER QUOTE $(q "SELECT QuoteNumber, Pricebook2.Name, CurrencyIsoCode FROM Quote WHERE QuoteNumber='00001158'")"
echo "PBE $(q "SELECT Product2.ProductCode, Pricebook2.Name, CurrencyIsoCode, UnitPrice, IsActive, ProductSellingModel.Name, ProductSellingModel.SellingModelType, ProductSellingModel.Status FROM PricebookEntry WHERE Product2.ProductCode IN ('MB-ACC','MB-ULT') ORDER BY Product2.ProductCode, Pricebook2.Name, CurrencyIsoCode")"
echo "PSMO $(q "SELECT Product2.ProductCode, ProductSellingModel.Name, ProductSellingModel.SellingModelType, IsDefault FROM ProductSellingModelOption WHERE Product2.ProductCode IN ('MB-ACC','MB-ULT')")"
echo "PRODUCTS $(q "SELECT ProductCode, IsActive, Type, ConfigureDuringSale, (SELECT Id FROM ProductRelatedComponents) FROM Product2 WHERE ProductCode IN ('MB-ACC','MB-ULT')" | head -c 1500)"
echo "SILVER ULT LINE $(q "SELECT Product2.ProductCode, PricebookEntry.ProductSellingModel.Name, StartDate, EndDate, SubscriptionTerm, SubscriptionTermUnit, Quantity, QuoteActionId FROM QuoteLineItem WHERE Quote.QuoteNumber='00001158' AND Product2.ProductCode IN ('MB-ULT','MB-ACC')")"
echo "SWAP SETTING $(sf data query --use-tooling-api --query "SELECT DeveloperName FROM ProductRelationshipType" --target-org target --json 2>&1 | jq -c '[.result.records[]?.DeveloperName]')"
echo "PRT $(q "SELECT Name, AssociationType, MainProductRoleCat, AssociatedProductRoleCat FROM ProductRelationshipType")"
echo "REL PRODUCTS $(q "SELECT Product.ProductCode, RelatedProduct.ProductCode, ProductRelationshipType.Name FROM RelatedProduct WHERE Product.ProductCode IN ('MB-ACC','MB-ULT') OR RelatedProduct.ProductCode IN ('MB-ACC','MB-ULT')" 2>&1 | head -c 1500)"
