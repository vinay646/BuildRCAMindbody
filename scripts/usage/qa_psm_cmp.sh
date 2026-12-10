#!/usr/bin/env bash
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
echo "PSM $(q "SELECT Id, Name, SellingModelType, PricingTerm, PricingTermUnit FROM ProductSellingModel WHERE Id IN ('0jPi80000000nITEAY','0jPi80000000nIVEAY')")"
echo "ORDER LINES PSM $(q "SELECT Order.OrderNumber, Product2.ProductCode, ProductSellingModel.Name, CreatedDate FROM OrderItem WHERE Order.OrderNumber IN ('00000317','00000318','00000328','00000329','00000332') AND Product2.ProductCode LIKE 'MB-%'")"
echo "SMS PSM OPTIONS $(q "SELECT ProductSellingModel.Name, IsDefault FROM ProductSellingModelOption WHERE Product2.ProductCode IN ('MB-SMS','MB-PAY','MB-MKT')")"
echo "PAY/MKT RCE $(q "SELECT RateCard.Name, Product.ProductCode, ProductSellingModel.Name, Status FROM RateCardEntry WHERE Product.ProductCode IN ('MB-PAY','MB-MKT','MB-SMS') AND Status='Active'")"
