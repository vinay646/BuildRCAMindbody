#!/usr/bin/env bash
# Read-only: the standard OrchestrateDunningRmndr flow (inputs, elements) and the Send Dunning Email action definition
API="/services/data/v$ORG_API"
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
sf project retrieve start --metadata "Flow:OrchestrateDunningRmndr" --target-org target --json > r.json 2>&1; echo "RETR $(jq -c '[.result.files[]? | .fullName]' r.json)"
f=$(find . -name "OrchestrateDunningRmndr.flow-meta.xml" | head -1); echo "FILE $f"; [ -n "$f" ] && printf "XML "; [ -n "$f" ] && tr -d '\n' < $f | sed 's/> *</></g; s/<locationX>[^<]*<\/locationX>//g; s/<locationY>[^<]*<\/locationY>//g' | head -c 7000; echo
echo "ACT $(sf api request rest "$API/actions/standard/blngSendDunningEmail" --target-org target 2>&1 | jq -c '{inputs: [.inputs[]? | {name, type, required, description}], outputs: [.outputs[]? | {name, type}]}')"
