#!/usr/bin/env bash
# CHANGES the org: Phase 2 dunning reference setup (queues, templates, payment term, retry rules, Strategic risk value attempt)
echo "QUEUES $(sf project deploy start --source-dir deploy/collections/main/default/queues --target-org target --wait 20 --json 2>&1 | jq -c '{s: .result.status, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}')"
python3 scripts/usage/py/p2_build.py
echo "RISK $(sf project deploy start --source-dir deploy/collections-risk --target-org target --wait 20 --json 2>&1 | jq -c '{s: .result.status, m: .message, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}')"
echo "RISKVALUES $(sf sobject describe --sobject CollectionPlan --target-org target --json | jq -c '[.result.fields[] | select(.name=="OverdueRiskIndicator") | .picklistValues[].value]')"
echo "QLIST $(sf data query -q "SELECT Name FROM Group WHERE Type = 'Queue' AND (Name LIKE 'Collections%' OR Name = 'DRO Fallout')" --target-org target --json | jq -c '[.result.records[].Name]')"
