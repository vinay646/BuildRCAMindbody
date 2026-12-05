#!/usr/bin/env bash
# Read-only: dunning workspaces – items, step definition groups, step definitions, dependencies
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end) | with_entries(select(.value != null and .value != false and (.key|test("Date$|ById$|SystemModstamp|IsDeleted|CurrencyIsoCode")|not)))] // .message'; }
for o in FulfillmentWorkspace FulfillmentWorkspaceItem FulfillmentStepDefinitionGroup FulfillmentStepDefinition FulfillmentStepDependencyDef; do
  echo "DESC $o $(sf sobject describe --sobject $o --target-org target --json | jq -c '[.result.fields[] | select(.name|test("^(Id|IsDeleted|CreatedDate|CreatedById|LastModifiedDate|LastModifiedById|SystemModstamp|LastViewedDate|LastReferencedDate|CurrencyIsoCode|OwnerId)$")|not) | "\(.name):\(.type)\(if .referenceTo|length>0 then "->"+(.referenceTo|join(",")) else "" end)"]' | head -c 1500)"
done
fl() { sf sobject describe --sobject $1 --target-org target --json | jq -r '[.result.fields[] | select(.type!="address" and .type!="location" and .type!="base64" and .type!="textarea") | .name] | join(", ")'; }
echo "WS $(q "SELECT $(fl FulfillmentWorkspace) FROM FulfillmentWorkspace")"
echo "WSI $(q "SELECT $(fl FulfillmentWorkspaceItem) FROM FulfillmentWorkspaceItem" | head -c 3000)"
echo "GRP $(q "SELECT $(fl FulfillmentStepDefinitionGroup) FROM FulfillmentStepDefinitionGroup" | head -c 3000)"
echo "STEPS $(q "SELECT $(fl FulfillmentStepDefinition) FROM FulfillmentStepDefinition ORDER BY StepDefinitionGroupId, Name" | head -c 9000)"
