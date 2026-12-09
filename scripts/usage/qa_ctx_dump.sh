#!/usr/bin/env bash
# READ ONLY: every context definition in the org, its versions, and for the active version: nodes, attributes, tags, mappings
R=$PWD; API="/services/data/v$ORG_API"
echo "LIST $(sf org list metadata --metadata-type ContextDefinition --target-org target --json | jq -c '[.result[]? | .fullName]')"
echo "CONNECT $(sf api request rest "$API/connect/context-definitions" --target-org target 2>/dev/null | jq -c '[.. | objects | select(has("developerName")) | {developerName, title: .title?, isActive: .isActive?, baseReference: .baseReference?, contextDefinitionId: .contextDefinitionId?}] | unique' | head -c 4000)"
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
for d in $(sf org list metadata --metadata-type ContextDefinition --target-org target --json | jq -r '.result[]?.fullName' | grep -v '__stdctx'); do
  sf project retrieve start --metadata "ContextDefinition:$d" --target-org target >/dev/null 2>&1
done
ls force-app/main/default/contextDefinitions
python3 "$R/scripts/usage/py/ctx_dump.py" force-app/main/default/contextDefinitions/*.xml
echo "== settings"; sf project retrieve start --metadata RevenueManagementSettings --metadata IndustriesPricingSettings --target-org target >/dev/null 2>&1
grep -h -i -E "context|Ctx" $(find force-app -name '*.settings-meta.xml') | sed 's/^ *//' | head -20
echo "== pricing procedures and their context"
sf data query --query "SELECT ApiName, Name, UsageType, ContextDefinitionId FROM ExpressionSet LIMIT 50" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'
sf data query --use-tooling-api --query "SELECT DeveloperName, ContextDefinitionApiName, Status, VersionNumber FROM ExpressionSetVersion WHERE Status='Active'" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'
