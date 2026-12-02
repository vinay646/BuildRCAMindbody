#!/usr/bin/env bash
# Read-only: active flows whose metadata mentions Location_count__c, and triggers on Opportunity
sf data query --use-tooling-api -q "SELECT Id, Definition.DeveloperName, ProcessType FROM Flow WHERE Status = 'Active'" --target-org target --json > fl.json
for id in $(jq -r '.result.records[].Id' fl.json); do
  sf data query --use-tooling-api -q "SELECT Definition.DeveloperName, Metadata FROM Flow WHERE Id = '$id'" --target-org target --json > one.json 2>/dev/null
  if grep -q 'Location_count__c' one.json; then jq -r '.result.records[0] | "\(.Definition.DeveloperName) | \(.Metadata.start.object) \(.Metadata.start.recordTriggerType) \(.Metadata.start.triggerType) | updates: \([.Metadata.recordUpdates[]? | [.object, .inputReference, ([.inputAssignments[]?.field]|join(","))] | join(":")] | join(" ; "))"' one.json; fi
done
sf data query --use-tooling-api -q "SELECT Name, Status FROM ApexTrigger WHERE TableEnumOrId = 'Opportunity'" --target-org target 2>&1 | tail -6
