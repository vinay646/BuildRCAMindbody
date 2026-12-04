#!/usr/bin/env bash
# Read-only: is the FX context setup still in the ACTIVE context definition version?
T=$(mktemp -d); cd $T; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "ContextDefinition:RLM_SalesTransactionContext" --target-org target >/dev/null 2>&1
f=$(find . -name "RLM_SalesTransactionContext*.xml" | head -1)
python3 - "$f" <<'P'
import sys, xml.etree.ElementTree as ET
NS='http://soap.sforce.com/2006/04/metadata'; n=lambda t:f'{{{NS}}}{t}'
r=ET.parse(sys.argv[1]).getroot()
for v in r.findall(n('contextDefinitionVersions')):
    act=v.findtext(n('isActive')); num=v.findtext(n('versionNumber')); sd=v.findtext(n('startDate'))
    attrs={}
    for nd in v.iter(n('contextNodes')):
        for a in nd.findall(n('contextAttributes')):
            t=a.findtext(n('title'))
            if t.startswith('MbFx'): attrs[t]=(nd.findtext(n('title')), a.findtext(n('fieldType')), a.findtext(n('transient')))
    maps=[]
    for m in v.findall(n('contextMappings')):
        for x in m.iter():
            if x.text and 'MB_FX' in x.text: maps.append((m.findtext(n('title')), x.tag.split('}')[1], x.text))
    print("CTXVER", num, "active", act, "start", sd, "attrs", attrs, "maps", maps[:6])
P
