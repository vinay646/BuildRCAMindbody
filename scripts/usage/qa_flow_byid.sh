#!/usr/bin/env bash
# Read-only: logic of flow version FID (default the renewal sync flow) + latest renewal quotes and their opportunity sync
FID=${FID:-301i800000BybhXAAR}
sf data query --use-tooling-api --query "SELECT Definition.DeveloperName, VersionNumber, Status, Metadata FROM Flow WHERE Id = '$FID'" --target-org target --json > f.json
jq -r '.result.records[0] | "FLOW \(.Definition.DeveloperName) v\(.VersionNumber) \(.Status)"' f.json
jq -c '.result.records[0].Metadata | {updates: [.recordUpdates[]? | {name, inputReference, fields: [.inputAssignments[]? | [.field, (.value.elementReference // .value.stringValue)]]}], creates: [.recordCreates[]? | {name, fields: [.inputAssignments[]? | [.field, (.value.elementReference // .value.stringValue)]]}], flowOrder: [.decisions[]? | {name, rules: [.rules[]? | {name, to: .connector.targetReference}]}]}' f.json
echo "RENEWALS $(sf data query --query "SELECT Id, QuoteNumber, OpportunityId, Opportunity.Name, Opportunity.SyncedQuoteId, IsSyncing, CreatedDate FROM Quote WHERE OriginalActionType = 'Renew' ORDER BY CreatedDate DESC LIMIT 4" --target-org target --json | jq -c '[.result.records[] | {Id, QuoteNumber, opp: .Opportunity.Name, oppSynced: .Opportunity.SyncedQuoteId, IsSyncing, CreatedDate}]')"
