#!/usr/bin/env bash
# Read-only-ish: reprice an older USD test quote and the FX GBP quote now
API="/services/data/v$ORG_API"
try() { sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"catalogRatesPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"d\",\"records\":[{\"referenceId\":\"q\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$1\"},\"Description\":\"diag\"}}]}}" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'; }
for n in "P02 Pricing Test" "FX Test GBP"; do Q=$(sf data query -q "SELECT Id FROM Quote WHERE Name = '$n' ORDER BY CreatedDate DESC LIMIT 1" --target-org target --json | jq -r '.result.records[0].Id'); echo "$n $Q: $(try $Q)"; done
sf data query -q "SELECT Id, QuoteNumber, CalculationStatus, LastModifiedDate, CreatedBy.Name FROM Quote WHERE LastModifiedDate = TODAY ORDER BY LastModifiedDate DESC LIMIT 8" --target-org target --json | jq -r '.result.records[]? | "\(.LastModifiedDate) \(.QuoteNumber) \(.CalculationStatus) \(.CreatedBy.Name)"'
