#!/usr/bin/env bash
# Read-only: input variables of flows used by DRO auto task steps (to learn what DRO passes)
for f in $(sf data query -q "SELECT FlowDefinitionName FROM FulfillmentStepDefinition WHERE StepType = 'AutoTask' AND FlowDefinitionName != null" --target-org target --json | jq -r '[.result.records[].FlowDefinitionName] | unique | .[]'); do
 n=${f#*__}
 echo "FLOW $f $(sf data query --use-tooling-api -q "SELECT Metadata FROM Flow WHERE Definition.DeveloperName = '$n' AND Status = 'Active'" --target-org target --json 2>&1 | jq -c '[.result.records[0].Metadata.variables[]? | select(.isInput) | {name, dataType, objectType, isCollection}]')"
done
for n in RLM_Create_Late_Fee RLM_WriteOffInvoices RLM_Create_Case_for_Collection RLM_Close_Collection_Plan_and_Associated_Cases; do
 echo "FLOW2 $n $(sf data query --use-tooling-api -q "SELECT Metadata FROM Flow WHERE Definition.DeveloperName = '$n' ORDER BY VersionNumber DESC LIMIT 1" --target-org target --json 2>&1 | jq -c '[.result.records[0].Metadata.variables[]? | select(.isInput) | {name, dataType, objectType}]')"
done
