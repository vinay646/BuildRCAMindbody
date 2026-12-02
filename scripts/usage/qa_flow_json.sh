#!/usr/bin/env bash
# Read-only: dump start, lookups, updates and decisions of one active flow
sf data query --use-tooling-api --query "SELECT VersionNumber, Metadata FROM Flow WHERE Definition.DeveloperName = '${FLOW:-Update_Location_Quote_on_Quote}' AND Status = 'Active'" --target-org target --json > f.json 2>/dev/null
jq -c '.result.records[0].Metadata | {start, recordLookups, recordUpdates, decisions, loops, assignments} | walk(if type == "object" then with_entries(select(.value != null and .value != [] and .value != false and (.key | test("^location|processMetadata|onnector$") | not))) else . end)' f.json | cut -c1-9000
