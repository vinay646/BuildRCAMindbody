#!/usr/bin/env bash
# Read-only: active flows on Quote / QuoteLineItem - entry criteria and what they update
mkdir -p qfl
for f in $(sf data query --query "SELECT ApiName, TriggerObjectOrEventLabel FROM FlowDefinitionView WHERE IsActive = true AND TriggerObjectOrEventLabel IN ('Quote','Quote Line Item')" --target-org target --json | jq -r '.result.records[] | .ApiName'); do
  sf project retrieve start --metadata "Flow:$f" --target-org target --output-dir qfl --json > /dev/null 2>&1
  x=$(find qfl -name "$f.flow-meta.xml" | head -1); [ -z "$x" ] && continue
  python3 - "$x" "$f" <<'P'
import sys,re
s=open(sys.argv[1]).read(); n=sys.argv[2]
st=re.search(r'<start>.*?</start>',s,re.S).group(0)
obj=re.search(r'<object>([^<]*)',st); trig=re.search(r'<recordTriggerType>([^<]*)',st); typ=re.search(r'<triggerType>([^<]*)',st)
filt=re.findall(r'<filters>\s*<field>([^<]*)</field>\s*<operator>([^<]*)</operator>\s*<value>\s*<\w+>([^<]*)<',st)
ff=re.search(r'<filterFormula>([^<]*)',st); req=re.search(r'<doesRequireRecordChangedToMeetCriteria>([^<]*)',st)
async_=('AsyncAfterCommit' in st)
upd=[]
for m in re.finditer(r'<recordUpdates>.*?</recordUpdates>',s,re.S):
    b=m.group(0); o=re.search(r'<object>([^<]*)',b); ir=re.search(r'<inputReference>([^<]*)',b)
    upd.append((o.group(1) if o else ir.group(1) if ir else '?')+':'+','.join(re.findall(r'<inputAssignments>\s*<field>([^<]*)',b)))
acts=re.findall(r'<actionName>([^<]*)</actionName>',s)
print(f"{n} | {obj.group(1) if obj else ''} {trig.group(1) if trig else ''} {typ.group(1) if typ else ''}{' async' if async_ else ''} | filters={filt} formula={(ff.group(1)[:150] if ff else '')} changedOnly={req.group(1) if req else ''} | updates={upd} | actions={acts}")
P
done
