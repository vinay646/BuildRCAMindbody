#!/usr/bin/env bash
# READ ONLY: why renewal uplift is not applied in QA
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "ASSET FIELDS $(sf sobject describe --sobject Asset --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Renew|Uplift";"i")) | {n:.name,t:.type,p:([.picklistValues[]?.value]|join("/"))}]')"
echo "QLI FIELDS $(sf sobject describe --sobject QuoteLineItem --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Renew|Uplift";"i")) | .name]')"
echo "CONTRACT FIELDS $(sf sobject describe --sobject Contract --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Renew|Uplift";"i")) | .name]')"
echo "RENEWAL QUOTES $(q "SELECT Id, QuoteNumber, Name, Status, CreatedDate, CreatedBy.Name, OriginalActionType FROM Quote WHERE OriginalActionType = 'Renew' ORDER BY CreatedDate DESC LIMIT 5")"
QL=$(q "SELECT Id FROM Quote WHERE OriginalActionType = 'Renew' ORDER BY CreatedDate DESC LIMIT 3" | jq -r '[.[].Id] | map("'"'"'"+.+"'"'"'") | join(",")')
QF=$(sf sobject describe --sobject QuoteLineItem --target-org target --json | jq -r '[.result.fields[] | select(.name|test("Renew|Uplift";"i")) | .name] | join(",")')
[ -n "$QL" ] && echo "RENEWAL LINES $(q "SELECT Quote.QuoteNumber, Product2.ProductCode, ListPrice, UnitPrice, NetUnitPrice, StartDate, EndDate, AssetId $( [ -n "$QF" ] && echo ", $QF") FROM QuoteLineItem WHERE QuoteId IN ($QL) AND ListPrice > 0 LIMIT 10")"
AF=$(sf sobject describe --sobject Asset --target-org target --json | jq -r '[.result.fields[] | select(.name|test("Renew|Uplift";"i")) | .name] | join(",")')
echo "SOURCE ASSETS $(q "SELECT Name, Product2.ProductCode, CurrentAmount, LifecycleEndDate $( [ -n "$AF" ] && echo ", $AF") FROM Asset WHERE Product2.ProductCode IN ('MB-ACC','MB-ULT','MB-STR') AND LifecycleEndDate != null ORDER BY CreatedDate DESC LIMIT 6")"
echo "ADJ ON RENEWAL LINES $( [ -n "$QL" ] && q "SELECT QuoteLineItem.Product2.ProductCode, AdjustmentSource, AdjustmentType, AdjustmentValue, Description FROM QuoteLinePriceAdjustment WHERE QuoteLineItem.QuoteId IN ($QL) LIMIT 15")"
echo "FLOWS $(sf data query --use-tooling-api --query "SELECT Definition.DeveloperName, VersionNumber, LastModifiedBy.Name, LastModifiedDate FROM Flow WHERE Status = 'Active' AND (Definition.DeveloperName LIKE '%Renew%' OR Definition.DeveloperName LIKE '%Uplift%')" --target-org target --json | jq -c '[.result.records[] | {n: .Definition.DeveloperName, v: .VersionNumber, by: .LastModifiedBy.Name, d: .LastModifiedDate[0:10]}]')"
echo "PRICING PROC $(sf data query --use-tooling-api --query "SELECT DeveloperName, Status, VersionNumber, LastModifiedDate FROM ExpressionSetDefinitionVersion WHERE DeveloperName LIKE '%Pricing%' ORDER BY LastModifiedDate DESC LIMIT 8" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)] // .message')"
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
for n in $(sf org list metadata --metadata-type ExpressionSetDefinition --target-org target --json | jq -r '.result[].fullName' | grep -i pricing); do sf project retrieve start --metadata "ExpressionSetDefinition:$n" --target-org target >/dev/null 2>&1; done
for f in $(find . -name "*.expressionSetDefinition-meta.xml"); do python3 - "$f" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
for v in re.findall(r'<versions>.*?</versions>', s, re.S):
    st=re.search(r'<status>(\w+)</status>',v); fn=re.search(r'<fullName>([^<]+)</fullName>',v)
    if not st or st.group(1)!='Active': continue
    steps=[re.sub(r'\s+',' ',x) for x in re.findall(r'<label>([^<]+)</label>',re.sub(r'<customElement>.*?</customElement>','',v,flags=re.S))]
    print('ACTIVE', fn.group(1), '| uplift steps:', [x for x in steps if re.search('uplift|renew',x,re.I)], '| all:', steps[:40])
PY
done
