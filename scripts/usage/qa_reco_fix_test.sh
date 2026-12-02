#!/usr/bin/env bash
# CHANGES QA test quote 00000444: lists its error logs, deletes the recommendation ones, retries the order
API="/services/data/v$ORG_API"
QT=$(sf data query --query "SELECT Id FROM Quote WHERE QuoteNumber = '00000444'" --target-org target --json | jq -r '.result.records[0].Id')
L=$(sf data query --query "SELECT Id, Category, Severity, ErrorMessage, ConfiguratorErrorMessage FROM RevenueTransactionErrorLog WHERE PrimaryRecordId = '$QT'" --target-org target --json | jq -c '[.result.records[] | del(.attributes)]')
echo "LOGS $(echo "$L" | cut -c1-900)"
for id in $(echo "$L" | jq -r '.[] | select((.ConfiguratorErrorMessage // "") | test("Recommended")) | .Id'); do echo "DELETE $id $(sf data delete record --sobject RevenueTransactionErrorLog --record-id $id --target-org target --json 2>&1 | jq -c '{status, message}')"; done
echo "ORDER $(sf api request rest "$API/actions/standard/createOrdersFromQuote" --method POST --body "{\"inputs\":[{\"quoteId\":\"$QT\"}]}" --target-org target 2>&1 | jq -c '.[0] | {isSuccess, errors, outputValues}' | cut -c1-600)"
