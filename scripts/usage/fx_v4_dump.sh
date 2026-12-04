#!/usr/bin/env bash
# Read-only: dump the FX steps/variables of the active pricing procedure and the MB_PBE_FX lookup table definition
T=$(mktemp -d); R=$PWD; cd $T; sf project generate --name p >/dev/null 2>&1; cd p
sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" "DecisionTable:MB_PBE_FX" --target-org target --json >/dev/null 2>&1
F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1)
python3 - "$F" <<'P'
import sys,re
s=open(sys.argv[1]).read()
for v in re.findall(r'<versions>(.*?)</versions>',s,re.S):
    if '<status>Active</status>' not in v: continue
    for blk in re.findall(r'<steps>(.*?)</steps>\s*(?=<steps>|<variables>|<versionNumber>|<status>|<startDate>|<label>|<fullName>|<apiName>|<decisionTable|</versions>)',v,re.S):
        n=re.search(r'<name>([^<]+)</name>',blk)
        if n and re.search(r'FX|Fx|USD|ListPrice|Getbasepricesfrompricebook|BasePrice',n.group(1)+blk[:400]):
            print("STEP", re.sub(r'\s+',' ',blk)[:1800]); print()
    for blk in re.findall(r'<variables>(.*?)</variables>',v,re.S):
        if re.search(r'FX|Fx|USD|MbFx',blk): print("VAR", re.sub(r'\s+',' ',blk)[:500])
    print("STEPORDER", re.findall(r'<steps>\s*(?:<[^>]+>[^<]*</[^>]+>\s*)*?<name>([^<]+)</name>',v)[:5])
P
D=$(find . -name 'MB_PBE_FX.decisionTable-meta.xml' | head -1); echo "DTXML"; sed 's/^\s*//' "$D" | tr -d '\n' | sed 's/></>\n</g' | grep -v "^<description\|^<\/" | head -80
