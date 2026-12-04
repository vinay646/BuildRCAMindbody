#!/usr/bin/env bash
# Read-only: evergreen selling models and whether Mindbody plans offer them; evergreen orders/contracts in QA
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "PSM $(q "SELECT Id, Name, SellingModelType, PricingTerm, PricingTermUnit, Status FROM ProductSellingModel WHERE SellingModelType = 'Evergreen'")"
echo "PSMO $(q "SELECT Product2.ProductCode, ProductSellingModel.Name FROM ProductSellingModelOption WHERE ProductSellingModel.SellingModelType = 'Evergreen' AND Product2.ProductCode LIKE 'MB-%'")"
echo "EVORDERS $(q "SELECT Order.OrderNumber, Order.Contract.ContractNumber, Order.Contract.EndDate, Order.Contract.ContractTerm, Product2.ProductCode, EndDate FROM OrderItem WHERE ProductSellingModel.SellingModelType = 'Evergreen' AND Order.Status = 'Activated' ORDER BY CreatedDate DESC LIMIT 5")"
