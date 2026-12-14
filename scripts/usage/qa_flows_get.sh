#!/usr/bin/env bash
# READ ONLY: print key parts of QA flows used at Closed Won / order billing account
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
for n in Create_Order_on_Closed_Won Order_Update_Billing_Account Update_Billing_Schedule_Group_with_Resolved_Payer_Billing_arrangment; do
  sf project retrieve start --metadata "Flow:$n" --target-org target >/dev/null 2>&1
  f=$(find . -name "$n.flow-meta.xml"); echo "=====FLOW $n"
  python3 - "$f" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
st=re.search(r'<start>.*?</start>',s,re.S); print('START', re.sub(r'\s+',' ',st.group(0))[:900] if st else None)
for tag in ['actionCalls','recordUpdates','recordLookups','assignments','decisions','formulas','recordCreates']:
    for m in re.finditer(r'<%s>.*?</%s>'%(tag,tag),s,re.S):
        b=re.sub(r'<location[XY]>\d+</location[XY]>','',m.group(0)); b=re.sub(r'\s+',' ',b)
        print(tag.upper(), b[:700])
PY
done
