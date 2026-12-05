#!/usr/bin/env bash
# Read-only: lists the buttons on the QA LOC test account, opportunity and quote pages (Playwright)
q() { sf data query --query "$1" --target-org target --json | jq -r '.result.records[0].Id // empty'; }
A=$(q "SELECT Id FROM Account WHERE Name = 'QA LOC 12050411 Location'"); O=$(q "SELECT Id FROM Opportunity WHERE Name LIKE 'QA LOC 12050411 deal D1%'"); Q=$(q "SELECT Id FROM Quote WHERE QuoteNumber = '00000624'"); OR=$(q "SELECT Id FROM Order WHERE OrderNumber = '00000261'")
jq -n --arg a "$A" --arg o "$O" --arg q "$Q" --arg r "$OR" '[{name:"u_account",path:"/lightning/r/Account/\($a)/view"},{name:"u_opp",path:"/lightning/r/Opportunity/\($o)/view"},{name:"u_quote",path:"/lightning/r/Quote/\($q)/view"},{name:"u_order",path:"/lightning/r/Order/\($r)/view"}]' > pages.json; cat pages.json
FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url')
T=$(mktemp -d); (cd $T && npm init -y >/dev/null && npm i playwright@1.49.1 >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1)
cp scripts/shots/buttons.mjs pages.json $T/; (cd $T && FRONTDOOR="$FRONT" node buttons.mjs); rm -rf shots; mkdir -p shots; cp $T/shots/*.png shots/ 2>/dev/null
