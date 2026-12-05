#!/usr/bin/env bash
# Runs the (temporarily re-activated) collections test copy from anonymous Apex to show the real fault, then deactivates it again
T=$(mktemp -d); mkdir -p $T/f/main/default/flows; F=$T/f/main/default/flows/MB_Collections_Create_Plans_Test.flow-meta.xml
python3 scripts/usage/py/gen_collections_flow.py admin@example.com $F >/dev/null
python3 - "$F" <<'P'
import sys,re; p=sys.argv[1]; s=open(p).read(); s=re.sub(r'<schedule>.*?</schedule><triggerType>Scheduled</triggerType>','',s); s=s.replace('<label>MB Collections - Create Plans</label>','<label>MB Collections - Create Plans (test copy)</label>'); open(p,'w').write(s)
P
sf project deploy start --source-dir $T/f --target-org target --wait 20 --json >/dev/null 2>&1
sf apex run --file scripts/usage/coll_fault.apex --target-org target --json 2>&1 | jq -r '.result.logs // .message' | grep -o 'FLOWRESULT.*\|FLOW_ELEMENT_ERROR[^|]*|[^|]*|[^|]*\|FLOW_ELEMENT_FAULT[^|]*|[^|]*|[^|]*' | head -20
./scripts/usage/coll_rm_copy.sh >/dev/null 2>&1; ./scripts/usage/coll_check.sh | grep -E "^(COUNT|FALLOUT)"; echo done
