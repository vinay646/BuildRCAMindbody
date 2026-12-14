#!/usr/bin/env bash
# READ ONLY: print Order_Activation_Retry_After_Task_Completion and Create_Contract_and_Assets (start, lookups, decisions, updates)
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
for n in Order_Activation_Retry_After_Task_Completion Create_Contract_and_Assets; do
  sf project retrieve start --metadata "Flow:$n" --target-org target >/dev/null 2>&1
  f=$(find . -name "$n.flow-meta.xml"); echo "=====FLOW $n"
  python3 - "$f" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
st=re.search(r'<start>.*?</start>',s,re.S); print('START', re.sub(r'\s+',' ',re.sub(r'<location[XY]>\d+</location[XY]>','',st.group(0)))[:900])
for tag in ['recordLookups','decisions','recordUpdates','recordCreates','actionCalls','loops','assignments','formulas']:
    for m in re.finditer(r'<%s>.*?</%s>'%(tag,tag),s,re.S):
        b=re.sub(r'<location[XY]>\d+</location[XY]>','',m.group(0)); b=re.sub(r'\s+',' ',b)
        print(tag.upper(), b[:650])
PY
done
