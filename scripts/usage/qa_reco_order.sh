#!/usr/bin/env bash
# CREATES test data in QA: quote on the account of quote 00000410 (TAM recommendation), priced, then tries to create the order
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end) else .message end'; }
mk() { sf api request rest "$API/sobjects/$1" --method POST --body "$2" --target-org target 2>&1 | jq -r '.id // (.[0].message // .)'; }
SRC=$(q "SELECT AccountId, Opportunity.Pricebook2Id, Opportunity.CurrencyIsoCode FROM Quote WHERE QuoteNumber = '00000410'"); ACC=$(echo "$SRC" | jq -r '.[0].AccountId'); PB=$(echo "$SRC" | jq -r '.[0].Opportunity.Pricebook2Id'); CUR=$(echo "$SRC" | jq -r '.[0].Opportunity.CurrencyIsoCode')
echo "ACCOUNT $(q "SELECT Name, Payer__c FROM Account WHERE Id = '$ACC'")"
PBE=$(q "SELECT Id, Product2Id, UnitPrice FROM PricebookEntry WHERE Product2.ProductCode = 'MB-ACC' AND Pricebook2Id = '$PB' AND CurrencyIsoCode = '$CUR' AND IsActive = true AND ProductSellingModel.Name = 'Term Monthly' LIMIT 1" | jq -c '.[0]')
D=$(date -u +%Y-%m-%d)
OPP=$(mk Opportunity "{\"Name\":\"QA TEST reco order\",\"AccountId\":\"$ACC\",\"StageName\":\"Prospecting\",\"CloseDate\":\"$D\",\"Pricebook2Id\":\"$PB\",\"CurrencyIsoCode\":\"$CUR\"}")
QT=$(mk Quote "{\"Name\":\"QA TEST reco order\",\"OpportunityId\":\"$OPP\",\"Pricebook2Id\":\"$PB\",\"RLM_TermMonths__c\":12,\"StartDate\":\"$D\"}")
LI=$(mk QuoteLineItem "{\"QuoteId\":\"$QT\",\"Product2Id\":$(echo $PBE | jq .Product2Id),\"PricebookEntryId\":$(echo $PBE | jq .Id),\"Quantity\":1,\"UnitPrice\":$(echo $PBE | jq .UnitPrice),\"BillingFrequency\":\"Monthly\",\"PeriodBoundary\":\"Anniversary\"}")
echo "CREATED opp=$OPP quote=$QT line=$LI"
sf api request rest "$API/actions/custom/apex/RepriceQuotesPST" --method POST --body "{\"inputs\":[{\"ids\":\"$QT\"}]}" --target-org target >/dev/null 2>&1; sleep 50
echo "QUOTE $(q "SELECT QuoteNumber, CalculationStatus, ValidationResult FROM Quote WHERE Id = '$QT'")"
echo "CONFIG LOG $(q "SELECT ErrorMessage, ConfiguratorErrorMessage, Severity FROM RevenueTransactionErrorLog WHERE PrimaryRecordId = '$QT'" | cut -c1-600)"
echo "ORDER $(sf api request rest "$API/actions/standard/createOrdersFromQuote" --method POST --body "{\"inputs\":[{\"quoteId\":\"$QT\"}]}" --target-org target 2>&1 | jq -c '.[0] | {isSuccess, errors, outputValues}' | cut -c1-900)"
