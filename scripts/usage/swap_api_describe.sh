#!/usr/bin/env bash
# READ ONLY
API="/services/data/v$ORG_API"
echo "DESC $(sf api request rest "$API/actions/standard/initiateSwap" --target-org target 2>&1 | tr -d '\n' | head -c 6000)"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[] | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR: " + .message) end'; }
echo "SWAP ACTIONS ALL $(q "SELECT Quote.QuoteNumber, Quote.Account.Name, Quote.Status, Quote.CreatedBy.Name, Quote.CreatedDate, Type, Subtype, SourceAsset.Product2.ProductCode, SourceAsset.CurrentQuantity FROM QuoteAction WHERE Type IN ('Swap','Upgrade','Downgrade') OR Subtype IN ('Swap','Upgrade','Downgrade') ORDER BY CreatedDate DESC LIMIT 10")"
