#!/usr/bin/env bash
# CHANGES dev context while diagnosing: removes the unused attribute MbUsdListPrice, restores the FX mappings, retries pricing
set -uo pipefail
R=$(pwd); API="/services/data/v$ORG_API"
Q=$(sf data query -q "SELECT Id FROM Quote WHERE Name = 'FX Test GBP' ORDER BY CreatedDate DESC LIMIT 1" --target-org target --json | jq -r '.result.records[0].Id')
QU=$(sf data query -q "SELECT Id FROM Quote WHERE CurrencyIsoCode = 'USD' AND Name = 'P02 Pricing Test' ORDER BY CreatedDate DESC LIMIT 1" --target-org target --json | jq -r '.result.records[0].Id')
try() { sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"catalogRatesPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"d\",\"records\":[{\"referenceId\":\"q\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$1\"},\"Description\":\"diag\"}}]}}" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'; }
T=$(mktemp -d); cd $T; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "ContextDefinition:RLM_SalesTransactionContext" --target-org target >/dev/null 2>&1
f=$(find . -name "RLM_SalesTransactionContext*.xml" | head -1); FX_REMOVE_ATTRS=MbUsdListPrice python3 "$R/scripts/usage/py/fx_ctx_patch.py" "$f"
sf project deploy start --source-dir force-app/main/default/contextDefinitions --target-org target --wait 30 --json | jq -c '{s: .result.status, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}'
sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1; sleep 20
echo "TRY GBP: $(try $Q)"; echo "TRY USD control: $(try $QU)"
cd "$R"; L=$(sf data query -q "SELECT Quote.CurrencyIsoCode, Quote.MB_FX_Rate__c, ListPrice, UnitPrice FROM QuoteLineItem WHERE QuoteId = '$Q'" --target-org target --json | jq -c '[.result.records[] | del(.attributes) | .Quote |= del(.attributes)]'); echo "GBP LINE $L"
