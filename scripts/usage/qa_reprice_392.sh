#!/usr/bin/env bash
# CHANGES QA: reprices renewal quote 00000392 and shows its line terms and prices
API="/services/data/v$ORG_API"
QID=$(sf data query --query "SELECT Id FROM Quote WHERE QuoteNumber = '00000392'" --target-org target --json | jq -r '.result.records[0].Id')
echo "REPRICE $(sf api request rest "$API/actions/custom/apex/RepriceQuotesPST" --method POST --body "{\"inputs\":[{\"ids\":\"$QID\"}]}" --target-org target 2>&1 | jq -c '[.[].isSuccess]')"; sleep 50
sf data query --query "SELECT QuoteNumber, CalculationStatus, LastPricedDate, TotalPrice FROM Quote WHERE Id = '$QID'" --target-org target --json | jq -c '[.result.records[] | del(.attributes)]'
sf data query --query "SELECT Product2.ProductCode, SubscriptionTerm, PricingTermCount, NetUnitPrice, TotalPrice FROM QuoteLineItem WHERE QuoteId = '$QID'" --target-org target --json | jq -c '[.result.records[] | [.Product2.ProductCode, .SubscriptionTerm, .PricingTermCount, .NetUnitPrice, .TotalPrice]]'
