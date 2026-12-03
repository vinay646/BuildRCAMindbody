#!/usr/bin/env bash
# Read-only: custom (non-inherited) context attributes on SalesTransaction/Item and their mappings
R=$(pwd); T=$(mktemp -d); cd $T; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "ContextDefinition:RLM_SalesTransactionContext" --target-org target >/dev/null 2>&1
python3 "$R/scripts/usage/py/ctx_unmapped.py" "$(find . -name 'RLM_SalesTransactionContext*.xml' | head -1)"
sf data query -q "SELECT Id, LastModifiedDate FROM ContextDefinition" --target-org target 2>&1 | tail -4
