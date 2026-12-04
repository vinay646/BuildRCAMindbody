#!/usr/bin/env bash
# Read-only: steps under "Set input unit price for lines without derived or last-trxn pricing" (active version), and the USD quote's waterfall around them
API="/services/data/v$ORG_API"
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target --json >/dev/null 2>&1
F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1)
python3 - "$F" <<'P'
import sys,re
s=open(sys.argv[1]).read()
for v in re.findall(r'<versions>(.*?)</versions>',s,re.S):
    if '<status>Active</status>' not in v: continue
    for b in re.findall(r'<steps>((?:(?!<steps>).)*?)</steps>',v,re.S):
        nm=re.findall(r'<name>([^<]+)</name>',b)[-1]; par=re.search(r'<parentStep>([^<]+)',b)
        if nm=='Setinputunitpriceforlineswithoutderivedpricingorlasttrxnpricing' or (par and par.group(1)=='Setinputunitpriceforlineswithoutderivedpricingorlasttrxnpricing'):
            cond=re.search(r'<advancedCondition>.*?</advancedCondition>',b,re.S)
            print("STEP", nm, "| cond", re.sub(r'\s+',' ',cond.group(0)) if cond else None, "| type", re.findall(r'<stepType>([^<]+)',b))
P
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)]'; }
X=$(q "SELECT Id, PriceWaterfallIdentifier FROM QuoteLineItem WHERE Quote.QuoteNumber = '00000553' AND Product2.ProductCode = 'MB-ACC' LIMIT 1"); L=$(echo "$X" | jq -r '.[0].Id'); W=$(echo "$X" | jq -r '.[0].PriceWaterfallIdentifier')
sf api request rest "$API/connect/core-pricing/waterfall/$L/${W##*:}" --target-org target 2>&1 | jq -c '.waterfall[] | select(.sequence>5 and .sequence<24) | {s: .sequence, n: .pricingElement.name, f: .inputParameters.filterRules.filterDataInput, fc: .inputParameters.filterRules.filterCriteria, out: .outputParameters}' | sed 's/^/USDWF /'
