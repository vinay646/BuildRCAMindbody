#!/usr/bin/env bash
# Read-only: triggerable/custom-field support for objects in the location design; Quote layouts and flexipage
API="/services/data/v$ORG_API"
for o in QuoteLineGroup OrderItemGroup QuoteLineItem OrderItem Asset AssetActionSource AssetAction BillingSchedule InvoiceLine ContactPointAddress; do
  echo "OBJ $o $(sf api request rest "$API/sobjects/$o/describe" --target-org target 2>/dev/null | jq -c '{triggerable, createable, updateable, custom:[.fields[] | select(.custom) | .name]}')"
done
echo "AAS FIELDS $(sf api request rest "$API/sobjects/AssetActionSource/describe" --target-org target 2>/dev/null | jq -c '[.fields[] | {n:.name, r:(.referenceTo|join(","))}]' | head -c 1500)"
echo "CPA TYPES $(sf api request rest "$API/sobjects/ContactPointAddress/describe" --target-org target 2>/dev/null | jq -c '[.fields[] | select(.name=="AddressType") | .picklistValues[].value]')"
echo "ACCT LEVELS $(sf api request rest "$API/sobjects/Account/describe" --target-org target 2>/dev/null | jq -c '[.fields[] | select(.name=="Account_Level__c") | .picklistValues[].value]')"
echo "LAYOUTS $(sf org list metadata --metadata-type Layout --target-org target --json | jq -c '[.result[]? | .fullName | select(startswith("Quote-"))]')"
echo "FLEXI $(sf org list metadata --metadata-type FlexiPage --target-org target --json | jq -c '[.result[]? | .fullName | select(test("Quote";"i"))]')"
echo "QUOTE ACTIONS $(sf org list metadata --metadata-type QuickAction --target-org target --json | jq -c '[.result[]? | .fullName | select(startswith("Quote."))]')"
echo "PROFILE LAYOUT $(sf data query --use-tooling-api --query "SELECT Layout.Name, Profile.Name, RecordTypeId FROM ProfileLayout WHERE TableEnumOrId = 'Quote'" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | [.Layout.Name, .Profile.Name]] | unique_by(.[0])')"
