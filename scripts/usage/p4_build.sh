#!/usr/bin/env bash
# CHANGES the org: redeploys MB Dunning - Send Reminder (risk-group check) and applies Phase 4 to the clone workspace
echo "FLOW $(sf project deploy start --source-dir deploy/dunning-reminder --target-org target --wait 20 --json 2>&1 | jq -c '{s: .result.status, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}')"
python3 scripts/usage/py/p4_build.py
