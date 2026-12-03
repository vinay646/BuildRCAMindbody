#!/usr/bin/env bash
# Read-only: was dev pricing failing before today's FX changes? recent error logs and last successfully priced quotes
sf data query -q "SELECT CreatedDate, PrimaryRecord.Name, ErrorCode, ErrorMessage FROM RevenueTransactionErrorLog ORDER BY CreatedDate DESC LIMIT 12" --target-org target --json | jq -r '.result.records[]? | "\(.CreatedDate) \(.PrimaryRecord.Name // "") \(.ErrorCode // "") \(.ErrorMessage // "" | .[0:160])"'
sf data query -q "SELECT QuoteNumber, Name, CalculationStatus, LastModifiedDate FROM Quote WHERE CalculationStatus = 'Completed' ORDER BY LastModifiedDate DESC LIMIT 5" --target-org target --json | jq -r '.result.records[]? | "\(.LastModifiedDate) \(.QuoteNumber) \(.Name) \(.CalculationStatus)"'
sf data query -q "SELECT CalculationStatus, COUNT(Id) n FROM Quote WHERE LastModifiedDate = LAST_N_DAYS:20 GROUP BY CalculationStatus" --target-org target --json | jq -c '[.result.records[]? | [.CalculationStatus, .n]]'
