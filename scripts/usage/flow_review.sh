#!/usr/bin/env bash
# Read-only: retrieve all active flows and dump the ones about billing arrangements or location count (start, lookups, decisions, creates, updates, assignments)
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
NAMES="$(sf data query -q "SELECT ApiName FROM FlowDefinitionView WHERE IsActive = true" --target-org target --json | jq -r '[.result.records[].ApiName | "Flow:" + .] | join(" ")') Flow:Update_Billing_schedule_groups_with_billing_arrangements"; echo "FLOWCOUNT $(echo $NAMES | wc -w)"
sf project retrieve start --metadata $NAMES --target-org target --json >/dev/null 2>&1
for f in $(grep -l -i -E "BillingArrangement|Location_count__c|Locationcount|Recal__c" force-app/main/default/flows/*.flow-meta.xml); do
  echo "=================== FLOW $(basename $f .flow-meta.xml) status=$(grep -o '<status>[^<]*' $f | head -1 | cut -c9-)"
  python3 - "$f" <<'P'
import sys,re
s=open(sys.argv[1]).read(); s=re.sub(r'<locationX>.*?</locationY>','',s,flags=re.S); s=re.sub(r'<processMetadataValues>.*?</processMetadataValues>','',s,flags=re.S)
def blocks(tag): return re.findall(rf'<{tag}>(.*?)</{tag}>',s,re.S)
def flat(b): return re.sub(r'\s+',' ',re.sub(r'<(/?)(connector|targetReference|defaultConnector|faultConnector|label)>','',b)).strip()
st=blocks('start'); print("START", flat(st[0])[:900] if st else "-")
for tag in ['recordLookups','decisions','recordCreates','recordUpdates','assignments','loops','actionCalls','subflows','formulas']:
    for b in blocks(tag): print(tag.upper(), flat(b)[:700])
P
done
