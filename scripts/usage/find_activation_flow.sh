#!/usr/bin/env bash
# READ ONLY: find the active flow that activates orders / creates "Order Activation Failed" tasks, and print its start + key steps
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
sf data query --use-tooling-api --query "SELECT Definition.DeveloperName FROM Flow WHERE Status = 'Active'" --target-org target --json 2>/dev/null | jq -r '.result.records[].Definition.DeveloperName' > all.txt
echo "COUNT $(wc -l < all.txt)"
# retrieve in batches
xargs -n 40 < all.txt | while read names; do args=""; for n in $names; do args="$args --metadata Flow:$n"; done; sf project retrieve start $args --target-org target >/dev/null 2>&1; done
for f in $(grep -l -E "Order Activation Failed|<stringValue>Activated</stringValue>" $(find . -name "*.flow-meta.xml")); do
  n=$(basename $f .flow-meta.xml)
  echo "HIT $n | $(sed -n '/<start>/,/<\/start>/p' $f | grep -o "<object>[^<]*\|<recordTriggerType>[^<]*\|<triggerType>[^<]*\|<pathType>[^<]*\|<field>[^<]*\|<stringValue>[^<]*\|<filterFormula>[^<]*" | tr '\n' ' ' | cut -c1-400)"
  grep -o "<description>[^<]*" $f | head -1 | cut -c1-400 | sed 's/^/  DESC /'
  python3 - "$f" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
for m in re.finditer(r'<(recordLookups|recordUpdates|decisions|actionCalls)>\s*<name>([^<]+)</name>\s*<label>([^<]+)</label>',s):
    print('  STEP', m.group(1), m.group(2))
for m in re.finditer(r'<recordLookups>\s*<name>(Get_Order\w*|Get_Order_Item\w*|Get_\w*Item\w*)</name>.*?</recordLookups>',s,re.S):
    print('  LOOKUP', re.sub(r'\s+',' ',m.group(0))[:500])
PY
done
