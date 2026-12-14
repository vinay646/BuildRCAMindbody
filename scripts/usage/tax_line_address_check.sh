#!/usr/bin/env bash
# READ ONLY: does the sales transaction context have line-level address attributes (for tax per quote line)?
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "ContextDefinition:RLM_SalesTransactionContext" --target-org target >/dev/null 2>&1
F=$(find . -name "*.contextDefinition-meta.xml" | head -1)
python3 - "$F" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
for m in re.finditer(r'<contextNodes>.*?</contextNodes>', s, re.S):
    b=m.group(0); t=re.search(r'<title>([^<]+)</title>',b)
    attrs=re.findall(r'<contextAttributes>.*?<title>([^<]+)</title>', b, re.S)
    hits=[a for a in attrs if re.search(r'Ship|Address|Street|City|State|Postal|Country|Zip|Tax', a, re.I)]
    if hits: print('NODE', t.group(1) if t else '?', hits)
for m in re.finditer(r'<contextAttributeMappings>(?:(?!<contextAttributeMappings>).)*?</contextAttributeMappings>', s, re.S):
    b=re.sub(r'\s+',' ',m.group(0))
    a=re.search(r'<contextAttribute>([^<]+)',b); qa=re.search(r'<queryAttribute>([^<]+)',b); o=re.search(r'<objectName>([^<]+)',b)
    if a and re.search(r'Ship|Address|Street|City|State|Postal|Country|Zip', a.group(1), re.I) and o and o.group(1) in ('QuoteLineItem','OrderItem','Quote','Order'):
        print('MAP', o.group(1), qa and qa.group(1), '->', a.group(1))
PY
