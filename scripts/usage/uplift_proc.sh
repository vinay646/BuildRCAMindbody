#!/usr/bin/env bash
# READ ONLY: price revision steps in the active pricing procedure
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target >/dev/null 2>&1
f=$(find . -name "RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml"); echo "FILE $f"
python3 - "$f" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
v=[x for x in re.findall(r'<versions>.*?</versions>',s,re.S) if '<status>Active</status>' in x][0]
for st in re.findall(r'<steps>.*?</steps>',v,re.S):
    lab=re.search(r'<label>([^<]+)</label>',st)
    if lab and re.search('revision|uplift',lab.group(1),re.I):
        print('STEP', re.sub(r'\s+',' ',st)[:2500])
PY
