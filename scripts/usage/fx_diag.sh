#!/usr/bin/env bash
# Read-only: compare the context XML of MbFloorPrice (works) and MbFxUsdListPrice (fails)
T=$(mktemp -d); cd $T; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "ContextDefinition:RLM_SalesTransactionContext" --target-org target >/dev/null 2>&1
f=$(find . -name "RLM_SalesTransactionContext*.xml" | head -1)
python3 - "$f" <<'P'
import re,sys
s=re.sub(r'>\s+<','><',open(sys.argv[1]).read())
for t in ['MbFloorPrice','MbFxUsdListPrice','MbNewLocationQty']:
    for m in re.finditer(r'<contextAttributes>(?:(?!<contextAttributes>).)*?<title>'+t+r'</title>(?:(?!<contextAttributes>).)*?</contextAttributes>', s):
        print(t, '::', m.group(0)[:900])
    print(t, 'occurrences', s.count('>'+t+'<'))
P
