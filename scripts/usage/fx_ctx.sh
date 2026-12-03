#!/usr/bin/env bash
# CHANGES the org: FX context attributes + Quote mappings (idempotent)
R=$(pwd); T=$(mktemp -d); cd $T; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "ContextDefinition:RLM_SalesTransactionContext" --target-org target >/dev/null 2>&1
f=$(find . -name "RLM_SalesTransactionContext*.xml" | head -1); python3 "$R/scripts/usage/py/fx_ctx_patch.py" "$f" || exit 1
sf project deploy start --source-dir force-app/main/default/contextDefinitions --target-org target --wait 30 --json | jq -c '{s: .result.status, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}'
