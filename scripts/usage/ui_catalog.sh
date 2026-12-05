#!/usr/bin/env bash
# Recon of Browse Catalogs on QA LOC UI quote 00000628 (no save)
Q=$(sf data query --query "SELECT Id FROM Quote WHERE QuoteNumber = '00000628'" --target-org target --json | jq -r '.result.records[0].Id')
FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url')
T=$(mktemp -d); (cd $T && npm init -y >/dev/null && npm i playwright@1.49.1 >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1)
jq -n --arg q "$Q" '{quote:$q}' > $T/flow.json; cp scripts/shots/ui_catalog.mjs $T/; (cd $T && FRONTDOOR="$FRONT" node ui_catalog.mjs)
rm -rf shots; mkdir -p shots; cp $T/shots/*.png shots/ 2>/dev/null
