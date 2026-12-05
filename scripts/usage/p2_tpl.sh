#!/usr/bin/env bash
# Read-only: bodies of the existing dunning email templates
for n in Early_Reminder Invoice_Due_Notice Suspension_Notice; do
 sf data query -q "SELECT Name, Subject, HtmlValue FROM EmailTemplate WHERE DeveloperName LIKE '${n}%'" --target-org target --json | jq -r '.result.records[0] | "TPL \(.Name) | \(.Subject) | \(.HtmlValue)"' | tr '\n' ' ' | head -c 3500; echo
done
