#!/usr/bin/env bash
# Read-only: find one clean head-office-pays chain
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
sf sobject describe -s BillingAccount --target-org target --json | jq -r '[.result.fields[] | select(.type=="reference") | .name] | join(",")'
echo "PAYERS $(q "SELECT Payer__c p, Payer__r.Name n, COUNT(Id) c FROM Account WHERE Payer__c != null GROUP BY Payer__c, Payer__r.Name ORDER BY COUNT(Id) DESC LIMIT 8")"
echo "POSTED $(q "SELECT Id, DocumentNumber, BillingAccount.Name, BillingAccountId, TotalAmountWithTax, CurrencyIsoCode FROM Invoice WHERE Status = 'Posted' ORDER BY TotalAmountWithTax DESC LIMIT 8")"
echo "ORDERS $(q "SELECT Id, OrderNumber, Account.Name, Account.Payer__r.Name, Account.Parent.Name, TotalAmount, CurrencyIsoCode, Quote.QuoteNumber, Quote.LineItemCount FROM Order WHERE Status = 'Activated' AND QuoteId != null ORDER BY TotalAmount DESC LIMIT 10")"
