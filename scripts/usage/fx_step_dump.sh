#!/usr/bin/env bash
# Read-only: active version top-level step order and full FX step XML; context attributes MbFx*
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target --json >/dev/null 2>&1
F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1)
python3 - "$F" <<'P'
import sys,re
s=open(sys.argv[1]).read()
for v in re.findall(r'<versions>(.*?)</versions>',s,re.S):
    if '<status>Active</status>' not in v: continue
    steps=re.findall(r'<steps>((?:(?!<steps>).)*?)</steps>',v,re.S)
    top=[]
    for b in steps:
        nm=re.findall(r'<name>([^<]+)</name>',b)[-1]; par=re.search(r'<parentStep>([^<]+)',b); sq=re.search(r'<sequenceNumber>(\d+)</sequenceNumber>\s*<shouldExpos',b)
        act=re.search(r'<isActive>(\w+)',b)
        if not par: top.append((int(sq.group(1)) if sq else -1, nm, act and act.group(1)))
        if 'MindbodyFX' in nm or (par and 'MindbodyFX' in par.group(1)) or nm=='Getbasepricesfrompricebook':
            print("STEPXML", nm, re.sub(r'\s+',' ',b)[-1400:]); print()
    print("TOP", sorted(top))
P
for o in MbFxUsdPrice MbFxRate; do echo "CTX $o $(sf data query -q "SELECT Id FROM ContextAttribute WHERE DeveloperName = '$o'" --target-org target --json 2>&1 | jq -c '.result.records|length // .message')"; done
