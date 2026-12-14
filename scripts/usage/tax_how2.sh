#!/usr/bin/env bash
# READ ONLY: tax rate lookup inputs - decision tables, context mapping for Ship_To_* / state, flows that fill QLI Ship_To_* fields
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "DT $(q "SELECT Id, DeveloperName, SetupName, SourceObject, Status, UsageType FROM DecisionTable WHERE DeveloperName LIKE '%Tax%' OR SetupName LIKE '%Tax%'")"
for D in $(q "SELECT Id FROM DecisionTable WHERE DeveloperName LIKE '%Tax%' OR SetupName LIKE '%Tax%'" | jq -r '.[].Id'); do
  echo "DTPARAM $D $(q "SELECT FieldName, Usage, Operator, Sequence FROM DecisionTableParameter WHERE DecisionTableId='$D' ORDER BY Sequence")"
done
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "ContextDefinition:RLM_SalesTransactionContext" --target-org target >/dev/null 2>&1
F=$(find . -name "*.contextDefinition-meta.xml" | head -1)
python3 - "$F" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
for m in re.finditer(r'<contextAttributeMappings>(?:(?!<contextAttributeMappings>).)*?</contextAttributeMappings>', s, re.S):
    b=re.sub(r'\s+',' ',m.group(0))
    if re.search(r'Ship_To|ShippingState|ShippingCountry|Shipping|Tax|State__c', b, re.I) and 'QuoteLineItem' in b or ('<objectName>Quote</objectName>' in b and re.search(r'Shipping',b)):
        a=re.search(r'<contextAttribute>([^<]+)',b); qa=re.search(r'<queryAttribute>([^<]+)',b); o=re.search(r'<objectName>([^<]+)',b)
        print('CTXMAP', o and o.group(1), qa and qa.group(1), '->', a and a.group(1))
PY
# flows that write Ship_To_*__c on QuoteLineItem
for n in $(sf data query --use-tooling-api --query "SELECT Definition.DeveloperName FROM Flow WHERE Status = 'Active'" --target-org target --json 2>/dev/null | jq -r '.result.records[].Definition.DeveloperName'); do echo $n; done > all.txt
xargs -n 40 < all.txt | while read names; do args=""; for n in $names; do args="$args --metadata Flow:$n"; done; sf project retrieve start $args --target-org target >/dev/null 2>&1; done
for f in $(grep -l -E "Ship_To_State__c|Ship_To_Street__c" $(find . -name "*.flow-meta.xml")); do
  n=$(basename $f .flow-meta.xml); echo "FLOW $n | $(sed -n '/<start>/,/<\/start>/p' $f | grep -o "<object>[^<]*\|<recordTriggerType>[^<]*\|<triggerType>[^<]*" | tr '\n' ' ')"
  grep -B2 -A4 "Ship_To_State__c" $f | grep -E "assignToReference|field>|elementReference|expression" | head -8 | sed 's/^ */  /'
  grep -o "<formulas>.*" $f >/dev/null; python3 - "$f" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
for m in re.finditer(r'<formulas>.*?</formulas>',s,re.S):
    b=re.sub(r'\s+',' ',m.group(0))
    if 'Ship' in b: print('  FORMULA', b[:400])
PY
done
