#!/usr/bin/env bash
# Opens the account in a headless browser and presses Swap on Accelerate x4 (stops at the first error/dialog; saves nothing)
U=$(sf org open --target-org target --url-only --path "/lightning/r/Account/001i800000DPZcbAAH/view" --json | jq -r '.result.url')
D=$(mktemp -d); cd "$D"; npm init -y >/dev/null; npm install playwright@1 >/dev/null 2>&1; npx playwright install --with-deps chromium >/dev/null 2>&1
cp "$GITHUB_WORKSPACE/scripts/usage/js/swap_ui.js" . ; node swap_ui.js "$U" 2>&1 | grep -v "^$"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[] | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR: " + .message) end'; }
echo "QA TYPES $(q "SELECT Type, Subtype, COUNT(Id) n FROM QuoteAction GROUP BY Type, Subtype")"
echo "SWAP QUOTES $(q "SELECT Quote.QuoteNumber, Quote.Account.Name, Quote.Status, Quote.CreatedBy.Name, Quote.CreatedDate, Type, Subtype, SourceAsset.Product2.ProductCode, (SELECT Product2.ProductCode, Quantity, StartDate, EndDate, SubscriptionTerm FROM QuoteLineItems) FROM QuoteAction WHERE Subtype IN ('SwapOut','SwapIn') ORDER BY CreatedDate DESC")"
