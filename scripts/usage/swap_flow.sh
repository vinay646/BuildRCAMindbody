#!/usr/bin/env bash
# READ ONLY: RLM_ARC_Assets swap path
echo "VERSIONS $(sf data query --use-tooling-api --query "SELECT VersionNumber, Status, LastModifiedBy.Name, LastModifiedDate FROM Flow WHERE Definition.DeveloperName='RLM_ARC_Assets' ORDER BY VersionNumber" --target-org target --json | jq -c '[.result.records[] | {v:.VersionNumber, s:.Status, by:.LastModifiedBy.Name, d:.LastModifiedDate[0:10]}]')"
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "Flow:RLM_ARC_Assets" --target-org target >/dev/null 2>&1
f=$(find . -name "RLM_ARC_Assets.flow-meta.xml"); wc -c $f
python3 - "$f" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
s2=re.sub(r'<location[XY]>\d+</location[XY]>','',s)
for tag in ['actionCalls','subflows','screens']:
    for m in re.finditer(r'<%s>.*?</%s>'%(tag,tag),s2,re.S):
        t=re.sub(r'\s+',' ',m.group(0))
        name=re.search(r'<name>([^<]+)</name>',t).group(1)
        if tag=='screens':
            print('SCREEN', name, re.findall(r'<fieldText>([^<]{0,80})',t)[:3], re.findall(r'<extensionName>([^<]+)',t)[:4])
        else:
            print(tag.upper(), name, t[:1500])
for m in re.finditer(r'<(assignments|decisions)>.*?</\1>',s2,re.S):
    t=re.sub(r'\s+',' ',m.group(0))
    if re.search('wap|Term|EndDate|Upgrade',t,re.I): print('LOGIC', t[:900])
PY
