#!/usr/bin/env bash
# Read-only: retrieves QA's payer / billing arrangement flows and prints their logic
mkdir -p qa-flows
for f in Order_Create_Billing_Arrangement_and_Billing_Arrangement_Lines Order_Update_Billing_Account; do
  sf project retrieve start --metadata "Flow:$f" --target-org target --output-dir qa-flows --json > /dev/null 2>&1
  x=$(find qa-flows -name "$f.flow-meta.xml" | head -1); echo "===== $f ($x)"
  [ -n "$x" ] && python3 - "$x" <<'P'
import sys,re
s=open(sys.argv[1]).read()
s=re.sub(r'<locationX>.*?</locationY>','',s,flags=re.S); s=re.sub(r'\s*<processMetadataValues>.*?</processMetadataValues>','',s,flags=re.S)
s=re.sub(r'>\s+<','><',s)
print(s[:7000])
P
done
echo "QUOTE RESOLVED PAYER FIELD $(sf sobject describe --sobject Quote --target-org target --json | jq -c '.result.fields[] | select(.name=="Resolved_Payer__c") | {calculated, calculatedFormula}')"
