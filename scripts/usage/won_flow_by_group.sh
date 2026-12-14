#!/usr/bin/env bash
# CHANGES QA: Create_Order_on_Closed_Won (Jogananda) - pass Order Creation Method = CreateOrderByGroup when the synced quote has location groups.
# Retrieves the live flow, patches it, deploys (new active version), prints the version numbers and the patched file.
ROOT=$(pwd); W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
ver() { sf data query --use-tooling-api --query "SELECT VersionNumber, Status, LastModifiedDate, LastModifiedBy.Name FROM Flow WHERE Definition.DeveloperName = 'Create_Order_on_Closed_Won' ORDER BY VersionNumber DESC LIMIT 3" --target-org target --json | jq -c '[.result.records[] | {v: .VersionNumber, s: .Status, d: .LastModifiedDate, by: .LastModifiedBy.Name}]'; }
echo "VERSIONS BEFORE $(ver)"
sf project retrieve start --metadata "Flow:Create_Order_on_Closed_Won" --target-org target >/dev/null 2>&1
F=$(find . -name "Create_Order_on_Closed_Won.flow-meta.xml"); cp "$F" /tmp/won_before.xml
python3 "$ROOT/scripts/usage/py/patch_won_flow.py" "$F"
echo "STATUS IN FILE $(grep -o '<status>[^<]*' $F)"
echo "DEPLOY $(sf project deploy start --source-dir $(dirname $F) --target-org target --wait 30 --json 2>&1 | jq -c '{status: .result.status, err: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}')"
echo "VERSIONS AFTER $(ver)"
echo "ACTIVE $(sf data query --use-tooling-api --query "SELECT ActiveVersion.VersionNumber, LatestVersion.VersionNumber FROM FlowDefinition WHERE DeveloperName = 'Create_Order_on_Closed_Won'" --target-org target --json | jq -c '[.result.records[] | {active: .ActiveVersion.VersionNumber, latest: .LatestVersion.VersionNumber}]')"
diff <(tr -s ' \n' < /tmp/won_before.xml) <(tr -s ' \n' < $F) | head -80 | sed 's/^/DIFF /'
echo "=====FILE Create_Order_on_Closed_Won.flow-meta.xml"; gzip -c "$F" | base64 -w0; echo; echo "=====END"
