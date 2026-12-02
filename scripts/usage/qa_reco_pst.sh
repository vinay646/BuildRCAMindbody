#!/usr/bin/env bash
# CHANGES QA test quote 00000444: reprices it via Place Sales Transaction (config skipped, then config run) and tries the order again
API="/services/data/v$ORG_API"
QT=$(sf data query --query "SELECT Id FROM Quote WHERE QuoteNumber = '00000444'" --target-org target --json | jq -r '.result.records[0].Id')
for cfg in Skip System; do
B="{\"pricingPref\":\"Force\",\"configurationPref\":{\"configurationMethod\":\"$cfg\"},\"graph\":{\"graphId\":\"g\",\"records\":[{\"referenceId\":\"refQuote\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$QT\"}}}]}}"
echo "PST $cfg $(sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "$B" --target-org target 2>&1 | jq -c '{isSuccess, errorResponse}' | cut -c1-900)"
sleep 20; echo "QUOTE $(sf data query --query "SELECT CalculationStatus, ValidationResult, TotalPrice FROM Quote WHERE Id = '$QT'" --target-org target --json | jq -c '[.result.records[] | del(.attributes)]')"
done
echo "ORDER $(sf api request rest "$API/actions/standard/createOrdersFromQuote" --method POST --body "{\"inputs\":[{\"quoteId\":\"$QT\"}]}" --target-org target 2>&1 | jq -c '.[0] | {isSuccess, errors}' | cut -c1-600)"
