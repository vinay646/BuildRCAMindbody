#!/usr/bin/env bash
# Read-only: how each version's ListPrice steps pass CurrencyIsoCode; MB_PBE_FX inputs and history
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" "DecisionTable:MB_PBE_FX" "DecisionTable:Price_Book_Entry_Decision_Table_v2" --target-org target --json >/dev/null 2>&1
F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1)
python3 - "$F" <<'P'
import sys,re
s=open(sys.argv[1]).read()
for v in re.findall(r'<versions>(.*?)</versions>',s,re.S):
    num=re.search(r'<versionNumber>(\d+)',v).group(1); st=re.search(r'<status>(\w+)',v).group(1)
    for blk in re.findall(r'<steps>((?:(?!<steps>).)*?)</steps>',v,re.S):
        if '<actionType>ListPrice</actionType>' not in blk: continue
        nm=re.findall(r'<name>([^<]+)</name>',blk)[-1]
        cur=re.search(r'<name>CurrencyIsoCode</name>\s*<output>\w+</output>\s*<type>(\w+)</type>\s*<value>([^<]*)',blk)
        lk=re.search(r'<name>LookUpApiName</name>.*?<value>([^<]*)',blk,re.S)
        print("V",num,st,nm,"| lookup",lk and lk.group(1),"| currency",cur and cur.groups())
P
for d in MB_PBE_FX Price_Book_Entry_Decision_Table_v2; do D=$(find . -name "$d.decisionTable-meta.xml"|head -1); echo "DT $d inputs: $(tr -d '\n' < $D | grep -o '<decisionTableParameters>.\{0,400\}</decisionTableParameters>' | grep '<usage>INPUT' | sed 's/.*<fieldName>\([^<]*\).*<isRequired>\([a-z]*\).*/\1(req=\2)/' | tr '\n' ' ')"; done
echo "HIST $(sf data query -q "SELECT Field, OldValue, NewValue, CreatedDate, CreatedBy.Name FROM DecisionTableHistory WHERE Parent.DeveloperName = 'MB_PBE_FX' ORDER BY CreatedDate DESC LIMIT 10" --target-org target --json 2>&1 | jq -c '[.result.records[]? | {f:.Field, o:.OldValue, n:.NewValue, d:.CreatedDate, by:.CreatedBy.Name}] // .message')"
