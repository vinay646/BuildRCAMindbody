#!/usr/bin/env bash
# CHANGES QA: reprices quote 00000421 and renews the SFS Test Region Account Accelerate again, after pricing option B
API="/services/data/v$ORG_API"
QID=$(sf data query --query "SELECT Id FROM Quote WHERE QuoteNumber = '00000421'" --target-org target --json | jq -r '.result.records[0].Id')
echo "REPRICE 421 $(sf api request rest "$API/actions/custom/apex/RepriceQuotesPST" --method POST --body "{\"inputs\":[{\"ids\":\"$QID\"}]}" --target-org target 2>&1 | jq -c '[.[].isSuccess]')"; sleep 50
QN=00000421 ./scripts/usage/qa_quote421.sh | sed 's/"PricebookEntry":{[^}]*}},//g' | cut -c1-1500
./scripts/usage/qa_renew_one.sh | grep -E 'RENEW|QUOTE|LINES' | cut -c1-900
