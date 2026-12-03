#!/usr/bin/env bash
# CHANGES dev (diagnosis, auto-rollback): A) only the USD lookup step  B) only the conversion step (formula ListPrice = ListPrice)
echo "######## A only lookup"; FX_ONLY=lookup ./scripts/usage/fx_pp_apply.sh && { echo "A OK"; ./scripts/usage/fx_pp_apply_revert.sh 2>/dev/null; }
echo "######## B only conversion, no new tags"; FX_ONLY=conv FX_NO_RATE=1 FX_FORMULA=ListPrice ./scripts/usage/fx_pp_apply.sh && echo "B OK"
