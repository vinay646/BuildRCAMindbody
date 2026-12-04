#!/usr/bin/env bash
# CHANGES the org: deactivate + reactivate the active pricing procedure version (forces a recompile), show errors, reprice GBP quotes
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
VID=$(q "SELECT Id FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' AND VersionNumber = 4" | jq -r '.[0].Id'); echo "VID $VID"
echo "OFF $(sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=false' --target-org target --json 2>&1 | jq -c '{status, message, name}')"
echo "STATE $(q "SELECT VersionNumber, IsActive FROM ExpressionSetVersion WHERE Id = '$VID'")"
sleep 5
echo "ON $(sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=true' --target-org target --json 2>&1 | jq -c '{status, message, name}')"
echo "STATE $(q "SELECT VersionNumber, IsActive FROM ExpressionSetVersion WHERE Id = '$VID'")"
sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target 2>&1 | head -c 200; echo; sleep 20
for n in 00000556 00000561; do Q=$(q "SELECT Id FROM Quote WHERE QuoteNumber = '$n'" | jq -r '.[0].Id')
  r=$(sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"catalogRatesPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"d\",\"records\":[{\"referenceId\":\"q\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$Q\"},\"Description\":null}}]}}" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'); sleep 8
  echo "QUOTE $n $r $(q "SELECT GrandTotal FROM Quote WHERE Id = '$Q'") $(q "SELECT Product2.ProductCode, UnitPrice, NetUnitPrice FROM QuoteLineItem WHERE QuoteId = '$Q' AND ParentQuoteLineItemId = null")"; done
