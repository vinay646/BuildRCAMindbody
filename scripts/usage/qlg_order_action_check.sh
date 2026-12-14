#!/usr/bin/env bash
# READ ONLY: createOrdersFromQuote inputs; revenue settings; live Won flow start
API="/services/data/v$ORG_API"
echo "DESCRIBE $(sf api request rest "$API/actions/standard/createOrdersFromQuote" --target-org target 2>&1 | tr -d '\n' | head -c 3000)"
echo "SETTINGS TYPES $(sf org list metadata --metadata-type Settings --target-org target --json 2>/dev/null | jq -c '[.result[].fullName | select(test("Revenue|Order|Quote|Industries";"i"))]')"
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
for s in $(sf org list metadata --metadata-type Settings --target-org target --json 2>/dev/null | jq -r '.result[].fullName | select(test("Revenue|Order|Quote";"i"))'); do sf project retrieve start --metadata "Settings:$s" --target-org target >/dev/null 2>&1; done
for f in $(find . -name "*.settings-meta.xml"); do echo "== $f"; grep -v "^<?xml" "$f" | grep -i -E "order|group|split|advanced" | head -30; done
