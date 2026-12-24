#!/usr/bin/env bash
# READ ONLY: renewal quote lines, price revision policies, and the new uplift flow
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "QLI PR FIELDS $(sf sobject describe --sobject QuoteLineItem --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Revision|Uplift|Renew|Asset|Pricing";"i")) | .name]')"
for N in 00001115 00001111 00001108; do
  echo "LINES $N $(q "SELECT Product2.ProductCode, ListPrice, UnitPrice, NetUnitPrice, UnitPriceUplift, ApplUnitPriceUpliftPct, PriceRevisionPolicyId, StartDate, EndDate FROM QuoteLineItem WHERE Quote.QuoteNumber='$N' ORDER BY ListPrice DESC LIMIT 4")"
done
echo "SRC ASSET $(q "SELECT Name, Product2.ProductCode, CurrentAmount, CurrentMrr, CurrentQuantity, UnitPriceUplift, (SELECT StartDate, EndDate, Amount, Quantity FROM AssetStatePeriods ORDER BY StartDate DESC LIMIT 1) FROM Asset WHERE Account.Name = 'Kori Skinner Acc' AND Product2.ProductCode IN ('MB-ACC','MB-ULT','MB-STR')")"
echo "POLICIES $(q "SELECT Id, Name, PricingSource, PriceRevisionPercentage, IsActive FROM PriceRevisionPolicy" 2>&1)"
echo "POLICY OBJ $(sf sobject describe --sobject PriceRevisionPolicy --target-org target --json 2>&1 | jq -c '[.result.fields[]? | .name]' | head -c 800)"
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "Flow:Quote_Line_Item_Set_Price_Revision_Policy_and_Uplift" --metadata "Flow:MB_Asset_Renewal_Term" --target-org target >/dev/null 2>&1
for f in $(find . -name "*.flow-meta.xml"); do echo "=====FLOW $(basename $f)"; python3 - "$f" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
st=re.search(r'<start>.*?</start>',s,re.S); print('START',re.sub(r'\s+',' ',re.sub(r'<location[XY]>\d+</location[XY]>','',st.group(0)))[:700] if st else '')
for tag in ['recordLookups','recordUpdates','assignments','decisions','formulas']:
    for m in re.finditer(r'<%s>.*?</%s>'%(tag,tag),s,re.S):
        print(tag.upper(), re.sub(r'\s+',' ',re.sub(r'<location[XY]>\d+</location[XY]>','',m.group(0)))[:600])
PY
done
