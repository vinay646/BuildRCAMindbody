#!/usr/bin/env bash
# READ ONLY
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[] | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR: " + .message) end'; }
echo "TAXRATE FIELDS $(sf sobject describe --sobject TaxRate --target-org target --json | jq -c '[.result.fields[] | select(.custom==true or (.name|test("Country|State|Rate$|Code"))) | {n:.name, v:[.picklistValues[]?.value]}]')"
echo "RATES $(q "SELECT Country, State, Rate, Customer_Type__c, TaxCode, IsActive, LastModifiedBy.Name, LastModifiedDate FROM TaxRate ORDER BY Country, State LIMIT 40" | head -c 4000)"
echo "ACCT FIELD $(sf data query --use-tooling-api --query "SELECT DeveloperName, CreatedBy.Name, CreatedDate FROM CustomField WHERE DeveloperName='Customer_Type' " --target-org target --json | jq -c '[.result.records[] | {n:.DeveloperName, by:.CreatedBy.Name, d:.CreatedDate[0:10]}]')"
echo "ACCT USE $(q "SELECT Customer_Type__c, COUNT(Id) n FROM Account GROUP BY Customer_Type__c")"
echo "QUOTE FIELD $(sf sobject describe --sobject Quote --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Customer_Type";"i")) | {n:.name, f:.calculatedFormula}]')"
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "ContextDefinition:RLM_SalesTransactionContext" --target-org target >/dev/null 2>&1
f=$(find . -name "RLM_SalesTransactionContext.contextDefinition-meta.xml")
echo "CTX MENTIONS $(grep -o -i 'Customer_Type[^<]*' $f | sort | uniq -c | tr '\n' ' ')"
python3 - "$f" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
for m in re.finditer(r'<(contextAttributes|contextAttributeMappings|contextAttrHydrationDetails|contextMappingNodes|contextNodeMappings)>.*?</\1>',s,re.S):
    t=re.sub(r'\s+',' ',m.group(0))
    if re.search('Customer_Type',t,re.I): print('CTX', t[:700])
PY
