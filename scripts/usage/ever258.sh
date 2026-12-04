#!/usr/bin/env bash
# Read-only: order 00000258 / contract 00000249 (evergreen) details
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
O=$(q "SELECT Id, OrderNumber, Status, Account.Name, EffectiveDate, EndDate, Quote.QuoteNumber, Quote.RLM_TermMonths__c, Quote.StartDate, Quote.EndDate FROM Order WHERE OrderNumber = '00000258'"); echo "ORDER $O"; OID=$(echo "$O" | jq -r '.[0].Id')
echo "ITEMS $(q "SELECT Product2.ProductCode, ProductSellingModel.Name, ServiceDate, EndDate, UnitPrice, Quantity, BillingFrequency2 FROM OrderItem WHERE OrderId = '$OID'" 2>/dev/null || q "SELECT Product2.ProductCode, ProductSellingModel.Name, ServiceDate, EndDate, UnitPrice FROM OrderItem WHERE OrderId = '$OID'")"
echo "ITEMS2 $(q "SELECT Product2.ProductCode, ProductSellingModel.Name, ServiceDate, EndDate, UnitPrice FROM OrderItem WHERE OrderId = '$OID'")"
echo "CONTRACT $(q "SELECT ContractNumber, Status, StartDate, EndDate, ContractTerm, Account.Name, CreatedDate, CreatedBy.Name FROM Contract WHERE ContractNumber = '00000249'")"
echo "ASSETS $(q "SELECT Name, Product2.ProductCode, LifecycleStartDate, LifecycleEndDate, RenewalTerm, RenewalTermUnit, CurrentMrr FROM Asset WHERE AccountId IN (SELECT AccountId FROM Order WHERE Id = '$OID') AND CreatedDate = TODAY ORDER BY CreatedDate DESC LIMIT 8")"
echo "BS $(q "SELECT BillingScheduleStartDate, BillingScheduleEndDate, Status FROM BillingSchedule WHERE ReferenceEntityId = '$OID'")"
