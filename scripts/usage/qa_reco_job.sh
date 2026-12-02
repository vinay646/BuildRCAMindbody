#!/usr/bin/env bash
# Read-only: reprice job result for quote 00000444 and its error logs
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)]'; }
QT=$(q "SELECT Id FROM Quote WHERE QuoteNumber = '00000444'" | jq -r '.[0].Id')
echo "JOB $(q "SELECT Status, ExtendedStatus, CreatedDate FROM AsyncApexJob WHERE ApexClass.Name = 'RepriceQuotesPST' AND CreatedDate = TODAY ORDER BY CreatedDate DESC LIMIT 2" | cut -c1-900)"
echo "LOG $(q "SELECT Category, ErrorMessage, ConfiguratorErrorMessage, CreatedDate FROM RevenueTransactionErrorLog WHERE CreatedDate = TODAY ORDER BY CreatedDate DESC LIMIT 3" | cut -c1-1200)"
