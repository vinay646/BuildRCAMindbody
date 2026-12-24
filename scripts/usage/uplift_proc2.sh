#!/usr/bin/env bash
# READ ONLY: every step in the active pricing procedure that uses the uplift or price revision
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target >/dev/null 2>&1
f=$(find . -name "RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml")
python3 - "$f" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
v=[x for x in re.findall(r'<versions>.*?</versions>',s,re.S) if '<status>Active</status>' in x][0]
steps=re.findall(r'<steps>.*?</steps>',v,re.S)
info={}
for st in steps:
    g=lambda t: (re.search(r'<%s>([^<]*)</%s>'%(t,t),re.sub(r'<customElement>.*?</customElement>|<advancedCondition>.*?</advancedCondition>','',st,flags=re.S)) or [None,''])[1]
    info[g('name')]=(g('label'),g('parentStep'),g('sequenceNumber'),g('actionType'),g('stepType'))
for st in steps:
    if 'UnitPriceUplift' in st or 'PriceRevision' in st:
        g=lambda t: (re.search(r'<%s>([^<]*)</%s>'%(t,t),re.sub(r'<customElement>.*?</customElement>|<advancedCondition>.*?</advancedCondition>','',st,flags=re.S)) or [None,''])[1]
        chain=[]; p=g('parentStep')
        while p: chain.append(f"{info.get(p,('?',))[0]} (#{info.get(p,('','','?'))[2]})"); p=info.get(p,('','',''))[1]
        outs=re.findall(r'<output>true</output>\s*<type>\w+</type>\s*<value>([^<]+)</value>',st)
        formula=re.findall(r'<name>formula-section-0-input</name>.*?<value>([^<]+)</value>',st,re.S)
        cond=re.findall(r'<sourceFieldName>([^<]+)</sourceFieldName>\s*(?:<value>([^<]*)</value>)?',st)
        print('USES', g('label'),'| seq',g('sequenceNumber'),'| action',g('actionType'),g('stepType'),'| parents',' < '.join(chain),'| outputs',outs[:4],'| formula',formula,'| cond',cond[:8])
PY
