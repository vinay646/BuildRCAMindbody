#!/usr/bin/env bash
# CHANGES dev context while diagnosing: reprice test quote; if it fails, remove FX mappings step by step and retry
set -uo pipefail
R=$(pwd); API="/services/data/v$ORG_API"
Q=$(sf data query -q "SELECT Id FROM Quote WHERE Name = 'FX Test GBP' ORDER BY CreatedDate DESC LIMIT 1" --target-org target --json | jq -r '.result.records[0].Id')
echo "FIELDS $(sf data query -q "SELECT MB_FX_Rate__c, MB_FX_Source_Pricebook_Id__c, MB_FX_Source_Currency__c FROM Quote WHERE Id = '$Q'" --target-org target --json | jq -c '.result.records // .message')"
try() { sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"catalogRatesPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"d\",\"records\":[{\"referenceId\":\"q\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$Q\"},\"Description\":\"diag\"}}]}}" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'; }
echo "TRY now: $(try)"
T=$(mktemp -d); cd $T; sf project generate --name c >/dev/null 2>&1; cd c
for rm in "MbUsdCurrency" "MbUsdCurrency,MbUsdPriceBook" "MbUsdCurrency,MbUsdPriceBook,MbFxRate"; do
  rm -rf force-app/main/default/contextDefinitions; sf project retrieve start --metadata "ContextDefinition:RLM_SalesTransactionContext" --target-org target >/dev/null 2>&1
  f=$(find . -name "RLM_SalesTransactionContext*.xml" | head -1); FX_REMOVE_MAPS=$rm python3 "$R/scripts/usage/py/fx_ctx_patch.py" "$f" | grep removed
  sf project deploy start --source-dir force-app/main/default/contextDefinitions --target-org target --wait 30 --json | jq -c '{s: .result.status, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}'
  sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1; sleep 15
  r=$(try); echo "TRY without [$rm]: $r"; echo "$r" | grep -q '"isSuccess":true' && break
done
