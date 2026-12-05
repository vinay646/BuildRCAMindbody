#!/usr/bin/env bash
# Read-only: Phase 2 dunning setup details
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message' | head -c 2000; }
echo "NOTERM $(q "SELECT Id, Name, AccountId, Account.Name FROM BillingAccount WHERE PaymentTermId = null")"
echo "TERMS $(q "SELECT Id, Name, Status, IsDefault FROM PaymentTerm")"
for o in PaymentRetryRule PaymentRetryRuleSet EmailTemplate Folder; do echo "F $o $(sf sobject describe --sobject $o --target-org target --json | jq -c '[.result.fields[] | select(.createable) | {n:.name, t:.type, req:((.nillable|not) and (.defaultedOnCreate|not)), p:([.picklistValues[]?.value]|join("|"))}]' | head -c 2500)"; done
echo "RULESET $(q "SELECT FIELDS(STANDARD) FROM PaymentRetryRuleSet LIMIT 2")"
echo "FOLDERS $(q "SELECT Id, Name, DeveloperName, Type, AccessType FROM Folder WHERE Type = 'EmailTemplate'")"
echo "TPL $(q "SELECT Id, Name, DeveloperName, FolderId, RelatedEntityType, Subject, TemplateType, UiType FROM EmailTemplate WHERE Name IN ('Early Reminder Email Template','Invoice Due Notice Email Template','Suspension Notice Email Template')")"
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
sf project retrieve start --metadata "CustomObject:CollectionPlan" --target-org target --json > r.json 2>&1; echo "RETR $(jq -c '{s:.status, files:[.result.files[]? | .fullName], m:.message}' r.json | head -c 500)"
f=$(find . -name "OverdueRiskIndicator.field-meta.xml" -o -name "CollectionPlan.object-meta.xml" | head -2); echo "FILES $f"; for x in $f; do grep -n -A30 "OverdueRiskIndicator" $x | head -40; done
