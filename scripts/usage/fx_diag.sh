#!/usr/bin/env bash
# CHANGES dev (diagnosis, auto-rollback): 1) drop the unused MbUsdPriceBook/MbUsdCurrency mappings and retry the FX steps; 2) FX steps without the exchange rate
R=$(pwd); T=$(mktemp -d); cd $T; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "ContextDefinition:RLM_SalesTransactionContext" --target-org target >/dev/null 2>&1
f=$(find . -name "RLM_SalesTransactionContext*.xml" | head -1); FX_REMOVE_MAPS=MbUsdPriceBook,MbUsdCurrency python3 "$R/scripts/usage/py/fx_ctx_patch.py" "$f" | grep -i 'removed'
sf project deploy start --source-dir force-app/main/default/contextDefinitions --target-org target --wait 30 --json | jq -c '{s: .result.status}'
cd "$R"; echo "######## TRY 1 (full steps, unused mappings removed)"; ./scripts/usage/fx_pp_apply.sh && { echo RESULT1 OK; ./scripts/usage/fx_test.sh; exit 0; }
echo "######## TRY 2 (no exchange rate in steps)"; FX_NO_RATE=1 FX_FORMULA='MbFxUsdListPrice' ./scripts/usage/fx_pp_apply.sh && { echo RESULT2 OK - rate tag is the problem; FX_X=1 ./scripts/usage/py/fx_pp_revert.py 2>/dev/null; }
