#!/usr/bin/env bash
# Read-only: pricing recipe and its lookup table mappings
sf data query -q "SELECT Id, DeveloperName, IsActive FROM PricingRecipe" --target-org target 2>&1 | tail -5
sf sobject describe -s PricingRecipeTableMapping --target-org target --json | jq -r '[.result.fields[] | select(.createable) | "\(.name):\(.type)\(if .type=="picklist" then "["+([.picklistValues[].value]|join("/"))+"]" else "" end)"] | join("  ")'
sf data query -q "SELECT FIELDS(STANDARD) FROM PricingRecipeTableMapping LIMIT 40" --target-org target --json | jq -c '.result.records[] | del(.attributes) | with_entries(select(.value != null and (.key|test("Created|LastModified|SystemModstamp|IsDeleted")|not)))'
