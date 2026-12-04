#!/usr/bin/env bash
# Read-only: order/contract 00000249 – evergreen lines, contract dates/term, assets
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "CONTRACT249 $(q "SELECT Id, ContractNumber, Status, StartDate, EndDate, ContractTerm, Account.Name, SBQQ__Order__c FROM Contract WHERE ContractNumber = '00000249'" 2>/dev/null)"
echo "CONTRACT249b $(q "SELECT Id, ContractNumber, Status, StartDate, EndDate, ContractTerm, Account.Name, ContractType__c, CreatedDate FROM Contract WHERE ContractNumber = '00000249'")"
O=$(q "SELECT Id, OrderNumber, Status, Account.Name, EffectiveDate, EndDate, ContractId, Contract.ContractNumber, QuoteId, Quote.QuoteNumber, Quote.RLM_TermMonths__c FROM Order WHERE OrderNumber = '00000249'"); echo "ORDER $O"
OID=$(echo "$O" | jq -r '.[0].Id'); CID=$(echo "$O" | jq -r '.[0].ContractId // empty')
echo "ITEMS $(q "SELECT Product2.ProductCode, ProductSellingModel.Name, ProductSellingModel.SellingModelType, ServiceDate, EndDate, PricingTermCount, UnitPrice, Quantity FROM OrderItem WHERE OrderId = '$OID'")"
echo "CONTRACTS_FROM_ORDER $(q "SELECT Id, ContractNumber, Status, StartDate, EndDate, ContractTerm, CreatedDate FROM Contract WHERE Id IN (SELECT ContractId FROM Order WHERE Id = '$OID')")"
echo "ACR $(q "SELECT Contract.ContractNumber, Contract.StartDate, Contract.EndDate, Contract.ContractTerm, Asset.Name, Asset.LifecycleStartDate, Asset.LifecycleEndDate, Asset.CurrentQuantity FROM AssetContractRelationship WHERE Asset.Id IN (SELECT AssetId FROM AssetActionSource WHERE ReferenceEntityItem.Id IN (SELECT Id FROM OrderItem WHERE OrderId = '$OID'))" 2>&1 | head -c 2500)"
echo "ASSETS $(q "SELECT Name, LifecycleStartDate, LifecycleEndDate, CurrentQuantity, CurrentMrr, RenewalTerm, RenewalTermUnit FROM Asset WHERE Id IN (SELECT AssetId FROM AssetActionSource WHERE ReferenceEntityItemId IN (SELECT Id FROM OrderItem WHERE OrderId = '$OID'))" 2>&1 | head -c 2500)"
echo "BS $(q "SELECT ReferenceEntityItem.Name, BillingScheduleStartDate, BillingScheduleEndDate, BillingTermUnit, Status FROM BillingSchedule WHERE ReferenceEntityId = '$OID'" 2>&1 | head -c 1500)"
