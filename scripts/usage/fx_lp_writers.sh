#!/usr/bin/env bash
# Read-only: steps in the active pricing version that write ListPrice (and their parents); quote 556 calc status
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target --json >/dev/null 2>&1
F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1)
python3 - "$F" <<'P'
import sys,re
s=open(sys.argv[1]).read()
for v in re.findall(r'<versions>(.*?)</versions>',s,re.S):
    if '<status>Active</status>' not in v: continue
    for b in re.findall(r'<steps>((?:(?!<steps>).)*?)</steps>',v,re.S):
        nm=re.findall(r'<name>([^<]+)</name>',b)[-1]; par=re.search(r'<parentStep>([^<]+)',b); sq=re.findall(r'<sequenceNumber>(\d+)</sequenceNumber>',b)
        outs=re.findall(r'<output>true</output>\s*<type>\w+</type>\s*<value>([^<]+)',b)
        if 'ListPrice' in outs: print("WRITER", nm, "parent", par and par.group(1), "seq", sq[-1:], "outs", outs, "action", re.findall(r'<actionType>([^<]+)',b))
    print("VARLP", [x for x in re.findall(r'<variables>(.*?)</variables>',v,re.S) if '<name>ListPrice</name>' in x][:1])
P
echo "Q556 $(q "SELECT QuoteNumber, CalculationStatus, LastModifiedDate, LastPricedDate, CurrencyIsoCode FROM Quote WHERE QuoteNumber = '00000556'" 2>&1)"
echo "Q556b $(q "SELECT QuoteNumber, CalculationStatus, LastModifiedDate FROM Quote WHERE QuoteNumber = '00000556'")"
