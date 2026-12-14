#!/usr/bin/env bash
# READ ONLY: why the line editor shows group name as null - compare QLG fields (flow-made vs PST-made) and UI row text
F=$(sf sobject describe --sobject QuoteLineGroup --target-org target --json | jq -r '[.result.fields[] | .name] | join(",")')
echo "QLG FIELDS $F"
for Q in 00000841 00000843 00000844; do
  echo "QLG $Q $(sf data query --query "SELECT $F FROM QuoteLineGroup WHERE Quote.QuoteNumber='$Q'" --target-org target --json | jq -c '[.result.records[] | del(.attributes) | with_entries(select(.value != null))]')"
done
echo "CTX MAPPING (group)"
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
for n in $(sf org list metadata --metadata-type ContextDefinition --target-org target --json | jq -r '.result[].fullName' | grep -i -E "SalesTransaction"); do
  sf project retrieve start --metadata "ContextDefinition:$n" --target-org target >/dev/null 2>&1
done
for f in $(find . -name "*.contextDefinition-meta.xml"); do echo "== $f"; python3 - "$f" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
# print node names and any mapping lines mentioning QuoteLineGroup / Group
for m in re.finditer(r'<contextNodes>.*?</contextNodes>', s, re.S):
    blk=m.group(0); title=re.search(r'<title>([^<]+)</title>',blk)
    if title and 'roup' in title.group(1):
        attrs=re.findall(r'<contextAttributes>.*?<title>([^<]+)</title>', blk, re.S)
        print('NODE', title.group(1), attrs[:40])
for m in re.finditer(r'<contextNodeMappings>.*?</contextNodeMappings>', s, re.S):
    blk=m.group(0)
    if 'QuoteLineGroup' in blk or 'LineGroup' in blk:
        print('MAP', re.sub(r'\s+',' ',blk)[:1500])
PY
done
