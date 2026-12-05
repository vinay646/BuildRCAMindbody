#!/usr/bin/env bash
# CREATES QA test records through the UI on the QA LOC Location account: New Opportunity, then New Quote; checks location counts
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
A=$(q "SELECT Id FROM Account WHERE Name = 'QA LOC 12050411 Location'" | jq -r '.[0].Id')
CD=$(date -u -d '+30 days' +%m/%d/%Y)
jq -n --arg a "$A" --arg cd "$CD" '{account:$a, opp:{text:{"Opportunity Name":"QA LOC UI opp", "Close Date":$cd}, pick:{"Stage":"Prospecting"}}, quote:{text:{"Quote Name":"QA LOC UI quote"}}}' > flow.json; cat flow.json
FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url')
T=$(mktemp -d); (cd $T && npm init -y >/dev/null && npm i playwright@1.49.1 >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1)
cp scripts/shots/ui_flow1.mjs flow.json $T/; (cd $T && FRONTDOOR="$FRONT" node ui_flow1.mjs) | tee ui.log; rm -rf shots; mkdir -p shots; cp $T/shots/*.png shots/ 2>/dev/null
O=$(grep -o 'OPP_ID 006\w*' ui.log | cut -d' ' -f2); Q=$(grep -o 'QUOTE_ID 0Q0\w*' ui.log | cut -d' ' -f2)
[ -n "$O" ] && echo "RESULT opp $(q "SELECT Name, Location_count__c, Pricebook2.Name, CurrencyIsoCode FROM Opportunity WHERE Id = '$O'")"
[ -n "$Q" ] && echo "RESULT quote $(q "SELECT QuoteNumber, Location_count__c, IsSyncing, Pricebook2.Name FROM Quote WHERE Id = '$Q'")"
echo "RESULT hierarchy accounts $(q "SELECT Name, Location_count__c FROM Account WHERE Name LIKE 'QA LOC 12050411%'")"
