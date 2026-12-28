#!/usr/bin/env bash
# READ ONLY: describe initiateSwap inputs; swap action on SilverStone quote 00001158
API="/services/data/v$ORG_API"
sf api request rest "$API/actions/standard/initiateSwap" --target-org target 2>&1 | jq -c '{inputs: [.inputs[]? | {name, type, sobjectType, required, description: (.description // "")[0:200]}], outputs: [.outputs[]? | .name]}'
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[] | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR: " + .message) end'; }
echo "QA FIELDS $(sf sobject describe --sobject QuoteAction --target-org target --json | jq -c '[.result.fields[] | .name]')"
echo "SILVER ACTIONS $(q "SELECT Type, SubType, EffectiveDate, (SELECT Product2.ProductCode, Quantity, StartDate, EndDate FROM QuoteLineItems) FROM QuoteAction WHERE Quote.QuoteNumber IN ('00001158','00001153')" )"
