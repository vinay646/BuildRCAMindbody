#!/usr/bin/env bash
# READ ONLY: does QA have createOrdersFromQuote (by group) and Advanced Order Creation; live Won flow start
API="/services/data/v$ORG_API"
sf api request rest "$API/actions/standard" --target-org target 2>&1 | jq -c '[.actions[]? | select(.name|test("rder";"i")) | .name]' | sed 's/^/ACTIONS /'
echo "DESCRIBE $(sf api request rest "$API/actions/standard/createOrdersFromQuote" --target-org target 2>&1 | jq -c '{inputs: [.inputs[]? | {name, type, required, description: (.description|.[0:160])}], outputs: [.outputs[]? | .name], err: (.[0].message? // null)}' 2>/dev/null)"
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "RevenueManagementSettings" --metadata "IndustriesRevenueSettings" --metadata "OrderSettings" --metadata "Flow:MB_Opportunity_Won_Create_Order" --target-org target >/dev/null 2>&1
for f in $(find . -name "*.settings-meta.xml"); do echo "== $f"; grep -v "^<?xml" "$f" | head -60; done
F=$(find . -name "MB_Opportunity_Won_Create_Order.flow-meta.xml"); echo "== LIVE WON FLOW"; sed -n '/<start>/,/<\/start>/p' $F | grep -v "location"
