#!/usr/bin/env bash
# READ ONLY: can standard tax use customer type as a lookup input? (no credential fields)
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[] | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR: " + .message) end'; }
echo "TAX TREATMENTS $(q "SELECT Name, Status, TaxCode, IsTaxable, TaxPolicy.Name FROM TaxTreatment" | head -c 1500)"
echo "DT $(q "SELECT Id, DeveloperName, MasterLabel, Status, SourceObject, LastModifiedBy.Name, LastModifiedDate FROM DecisionTable WHERE DeveloperName LIKE '%Tax%' OR MasterLabel LIKE '%Tax%'" | head -c 2000)"
for DT in $(q "SELECT Id FROM DecisionTable WHERE DeveloperName LIKE '%Tax%' OR MasterLabel LIKE '%Tax%'" | jq -r '.[]?.Id'); do
  echo "DTPARAMS $DT $(q "SELECT FieldName, Usage, Operator, DataType, Sequence FROM DecisionTableParameter WHERE DecisionTableId='$DT' ORDER BY Sequence")"
done
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
for n in $(sf org list metadata --metadata-type ContextDefinition --target-org target --json | jq -r '.result[]?.fullName' | grep -iE "Sales|Transaction|RLM"); do echo "CTX $n"; sf project retrieve start --metadata "ContextDefinition:$n" --target-org target >/dev/null 2>&1; done
for f in $(find . -name "*.contextDefinition-meta.xml"); do echo "=====CTXTAX $(basename $f)"; python3 - "$f" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
for m in re.finditer(r'<contextAttributes>.*?</contextAttributes>',s,re.S):
    t=re.sub(r'\s+',' ',m.group(0))
    if re.search(r'Tax|Shipping|AccountType|CustomerType|Exempt',t,re.I): print('ATTR', t[:300])
PY
done | head -60
echo "ACCOUNT FIELDS $(sf sobject describe --sobject Account --target-org target --json | jq -c '[.result.fields[] | select(.name|test("^Type$|Customer|Exempt|Account_Level";"i")) | {n:.name, t:.type, v:[.picklistValues[]?.value]}]')"
echo "ACCOUNT TYPE USE $(q "SELECT Type, COUNT(Id) n FROM Account GROUP BY Type")"
