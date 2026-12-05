#!/usr/bin/env bash
# CHANGES the org: redeploy the reminder flow (accepts more input names, diagnostic failure) and re-run the real orchestration test (nothing owed)
echo "FLOW $(sf project deploy start --source-dir deploy/dunning-reminder --target-org target --wait 20 --json 2>&1 | jq -c '{s: .result.status, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}')"
python3 scripts/usage/py/dro_rename_test.py
