#!/usr/bin/env bash
# Read-only: custom fields and help text on Account, Contact, Opportunity, Quote
for o in Account Contact Opportunity Quote; do
  echo "$o $(sf sobject describe --sobject $o --target-org target --json | jq -c '[.result.fields[] | select(.custom) | [.name, .label, (if .inlineHelpText then "H" else "" end)]]')"
done
