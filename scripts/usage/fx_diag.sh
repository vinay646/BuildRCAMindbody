#!/usr/bin/env bash
# CHANGES dev: deploy FX quote pieces (dated-rate flow); diagnostic: FX steps using the standard price book lookup table (auto-rollback if pricing fails)
sf project deploy start --source-dir deploy/fx-quote --target-org target --wait 30 --json | jq -c '{s: .result.status, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | "\(.fullName): \(.problem)"]}'
FX_STD_DT=1 ./scripts/usage/fx_pp_apply.sh; echo "exit $?"
