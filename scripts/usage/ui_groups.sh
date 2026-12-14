#!/usr/bin/env bash
# READ ONLY UI recon of quote line groups on Adidas quote 00000841 (no save)
Q=$(sf data query --query "SELECT Id FROM Quote WHERE QuoteNumber = '00000841'" --target-org target --json | jq -r '.result.records[0].Id')
FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url')
T=$(mktemp -d); (cd $T && npm init -y >/dev/null && npm i playwright@1.49.1 >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1)
jq -n --arg q "$Q" '{quote:$q, groups:["Adidas Location","Adidas Location Self"]}' > $T/flow.json; cp scripts/shots/ui_groups.mjs $T/; (cd $T && FRONTDOOR="$FRONT" node ui_groups.mjs)
rm -rf shots; mkdir -p shots; cp $T/shots/*.png shots/ 2>/dev/null
