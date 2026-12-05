#!/usr/bin/env bash
# Read-only: Orchestrate Transaction action definition, FulfillmentPlan fields, existing billing plans' link to collection plans
API="/services/data/v$ORG_API"
echo "ACTIONS $(sf api request rest "$API/actions/standard" --target-org target 2>&1 | jq -c '[.actions[]? | select(.name|test("(?i)orchestr|dunning")) | {name, label, type}]')"
for a in $(sf api request rest "$API/actions/standard" --target-org target 2>&1 | jq -r '.actions[]? | select(.name|test("(?i)orchestr")) | .name'); do
  echo "DEF $a $(sf api request rest "$API/actions/standard/$a" --target-org target 2>&1 | jq -c '{inputs: [.inputs[]? | {name, type, required, description}], outputs: [.outputs[]? | {name, type}]}' | head -c 2500)"; done
echo "FPFIELDS $(sf sobject describe --sobject FulfillmentPlan --target-org target --json | jq -c '[.result.fields[] | {n:.name, t:.type, r:(.referenceTo|join(","))}]' | head -c 3000)"
F=$(sf sobject describe --sobject FulfillmentPlan --target-org target --json | jq -r '[.result.fields[] | select(.type=="reference" or .name=="Name" or .name=="Status" or .name=="UsageType") | .name] | join(", ")')
echo "BPLANS $(sf data query -q "SELECT $F FROM FulfillmentPlan WHERE UsageType = 'Billing' ORDER BY CreatedDate DESC LIMIT 3" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)] // .message' | head -c 2000)"
