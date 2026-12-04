#!/usr/bin/env bash
# Read-only: screenshots of one real new-business chain (account → quote → order → asset → billing → invoice) for the management deck
set -uo pipefail
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
ORD=$(q "SELECT Id, QuoteId, AccountId, OpportunityId, Quote.QuoteNumber FROM Order WHERE Status = 'Activated' AND QuoteId != null AND Quote.LineItemCount > 1 ORDER BY CreatedDate DESC LIMIT 1" | jq -c '.[0]')
echo "order $ORD"
OID=$(echo "$ORD" | jq -r .Id); QID=$(echo "$ORD" | jq -r .QuoteId); AID=$(echo "$ORD" | jq -r .AccountId); OPP=$(echo "$ORD" | jq -r .OpportunityId)
QLI=$(q "SELECT Id FROM QuoteLineItem WHERE QuoteId = '$QID' ORDER BY TotalPrice DESC LIMIT 1" | jq -r '.[0].Id')
AST=$(q "SELECT Id FROM Asset WHERE AccountId = '$AID' ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].Id // empty')
CON=$(q "SELECT Id FROM Contract WHERE AccountId = '$AID' ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].Id // empty')
BS=$(q "SELECT Id FROM BillingSchedule ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].Id // empty')
INV=$(q "SELECT Id FROM Invoice WHERE Status = 'Posted' ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].Id // empty')
PARENT=$(q "SELECT Id FROM Account WHERE Id IN (SELECT ParentId FROM Account WHERE ParentId != null) AND ParentId = null ORDER BY LastModifiedDate DESC LIMIT 1" | jq -r '.[0].Id // empty')
CHILD=$(q "SELECT Id FROM Account WHERE Payer__c != null ORDER BY LastModifiedDate DESC LIMIT 1" | jq -r '.[0].Id // empty')
GBPQ=$(q "SELECT Id FROM Quote WHERE CurrencyIsoCode = 'GBP' AND MB_FX_Rate__c != null AND LineItemCount > 0 ORDER BY LastModifiedDate DESC LIMIT 1" | jq -r '.[0].Id // empty')
APPR=$(q "SELECT Id FROM Quote WHERE Status IN ('In Review','Approved') AND LineItemCount > 0 ORDER BY LastModifiedDate DESC LIMIT 1" | jq -r '.[0].Id // empty')
jq -n --arg a "$AID" --arg p "$PARENT" --arg c "$CHILD" --arg o "$OPP" --arg q "$QID" --arg l "$QLI" --arg g "$GBPQ" --arg ap "$APPR" --arg or "$OID" --arg as "$AST" --arg ct "$CON" --arg b "$BS" --arg i "$INV" '[
 {name:"01_account", path:"/lightning/r/Account/\($a)/view"},
 {name:"02_hierarchy_parent", path:"/lightning/r/Account/\($p)/view"},
 {name:"03_payer_child", path:"/lightning/r/Account/\($c)/view"},
 {name:"04_opportunity", path:"/lightning/r/Opportunity/\($o)/view"},
 {name:"05_quote", path:"/lightning/r/Quote/\($q)/view"},
 {name:"06_quote_lines", path:"/lightning/r/Quote/\($q)/related/QuoteLineItems/view"},
 {name:"07_quote_line", path:"/lightning/r/QuoteLineItem/\($l)/view"},
 {name:"08_quote_gbp", path:"/lightning/r/Quote/\($g)/view"},
 {name:"09_approval_quote", path:"/lightning/r/Quote/\($ap)/view"},
 {name:"10_order", path:"/lightning/r/Order/\($or)/view"},
 {name:"11_contract", path:"/lightning/r/Contract/\($ct)/view"},
 {name:"12_asset", path:"/lightning/r/Asset/\($as)/view"},
 {name:"13_billing_schedule", path:"/lightning/r/BillingSchedule/\($b)/view"},
 {name:"14_invoice", path:"/lightning/r/Invoice/\($i)/view"}
] | map(select(.path | test("/r/[A-Za-z]+//") | not))' > shots.json
cat shots.json | jq -c '.[] | [.name, .path]'
FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url')
T=$(mktemp -d); (cd $T && npm init -y >/dev/null && npm i playwright@1.49.1 >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1); echo "playwright ready: $?"
cp scripts/shots/shoot.mjs $T/; cp shots.json $T/; (cd $T && FRONTDOOR="$FRONT" node shoot.mjs); mkdir -p shots; cp $T/shots/*.png shots/ 2>/dev/null; ls -la shots | head -20
