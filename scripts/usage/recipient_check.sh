#!/usr/bin/env bash
# READ ONLY: recipient objects (service address per line?) and how they map into the sales transaction context
API="/services/data/v$ORG_API"
sf api request rest "$API/sobjects" --target-org target 2>/dev/null | jq -r '.sobjects[].name' | grep -i -E "recipient" | sed 's/^/OBJ /'
for o in $(sf api request rest "$API/sobjects" --target-org target 2>/dev/null | jq -r '.sobjects[].name' | grep -i -E "^(Quote|SalesTransaction|Order).*Recipient"); do
  echo "FIELDS $o $(sf sobject describe --sobject $o --target-org target --json | jq -c '[.result.fields[] | select(.custom==false) | .name]')"
done
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "ContextDefinition:RLM_SalesTransactionContext" --target-org target >/dev/null 2>&1
F=$(find . -name "*.contextDefinition-meta.xml" | head -1)
python3 - "$F" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
for m in re.finditer(r'<contextAttributeMappings>(?:(?!<contextAttributeMappings>).)*?</contextAttributeMappings>', s, re.S):
    b=re.sub(r'\s+',' ',m.group(0))
    a=re.search(r'<contextAttribute>([^<]+)',b); qa=re.search(r'<queryAttribute>([^<]+)',b); o=re.search(r'<objectName>([^<]+)',b)
    if a and 'Recipient' in a.group(1): print('MAP', o and o.group(1), qa and qa.group(1), '->', a.group(1))
PY
