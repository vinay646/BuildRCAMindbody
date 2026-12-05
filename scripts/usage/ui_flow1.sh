#!/usr/bin/env bash
OPP_ID=006i8000003BCKHAA4; N="QA LOC UI opp 0439"
# CREATES QA test records through the UI on the QA LOC Location account: New Opportunity, then New Quote; checks location counts
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
A=$(q "SELECT Id FROM Account WHERE Name = 'QA LOC 12050411 Location'" | jq -r '.[0].Id'); ST=$(date -u +%H%M); N="QA LOC UI opp $ST"
CD=$(date -u -d '+30 days' +%m/%d/%Y); SD=$(date -u +%m/%d/%Y)
FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url')
T=$(mktemp -d); (cd $T && npm init -y >/dev/null && npm i playwright@1.49.1 >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1)
jq -n --arg a "$A" --arg n "$N" --arg cd "$CD" --arg sd "$SD" '{mode:"opp", account:$a, opp:{text:{"Opportunity Name":$n, "Close Date":$cd, "Term (Months)":"12", "Start Date":$sd}}, quote:{}}' > $T/flow.json
cp scripts/shots/ui_flow1.mjs $T/; if [ -z "$OPP_ID" ]; then (cd $T && FRONTDOOR="$FRONT" node ui_flow1.mjs); fi
sleep 10; O=${OPP_ID:-$(q "SELECT Id FROM Opportunity WHERE Name = '$N'" | jq -r '.[0].Id // empty')}; echo "RESULT opp $(q "SELECT Id, Name, StageName, Location_count__c, Pricebook2.Name, CurrencyIsoCode FROM Opportunity WHERE Name = '$N'")"
if [ -n "$O" ]; then
  jq -n --arg a "$A" --arg o "$O" --arg n "QA LOC UI quote $ST" '{mode:"quote", account:$a, oppId:$o, opp:{}, quote:{text:{"Quote Name":$n}, pick:{"Billing Frequency":"Monthly"}}}' > $T/flow.json
  FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url'); (cd $T && FRONTDOOR="$FRONT" node ui_flow1.mjs)
  sleep 10; echo "RESULT quotes $(q "SELECT QuoteNumber, Name, Location_count__c, IsSyncing, Pricebook2.Name FROM Quote WHERE OpportunityId = '$O'")"
fi
echo "RESULT hierarchy accounts $(q "SELECT Name, Location_count__c FROM Account WHERE Name LIKE 'QA LOC 12050411%'")"
rm -rf shots; mkdir -p shots; cp $T/shots/*.png shots/ 2>/dev/null
