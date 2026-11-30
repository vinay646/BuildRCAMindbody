#!/usr/bin/env bash
# Read-only: QA payer formulas and the flows on Account/Quote/Order/Opportunity
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] else .message end'; }
sf sobject describe --sobject Account --target-org target --json | jq -r '.result.fields[] | select(.name=="Resolved_Payer_Id__c") | .calculatedFormula'
echo "FLOWS $(q "SELECT ApiName, ProcessType, TriggerType, TriggerObjectOrEventLabel, IsActive FROM FlowDefinitionView WHERE IsActive = true AND TriggerObjectOrEventLabel IN ('Account','Quote','Order','Opportunity','Billing Schedule Group')")"
for f in $(sf data query --query "SELECT ApiName FROM FlowDefinitionView WHERE IsActive = true AND TriggerObjectOrEventLabel IN ('Account','Quote','Order','Opportunity')" --target-org target --json | jq -r '.result.records[].ApiName'); do
  sf project retrieve start --metadata "Flow:$f" --target-org target --output-dir /tmp/fl --json >/dev/null 2>&1
  x=$(find /tmp/fl -name "$f.flow-meta.xml" | head -1)
  [ -n "$x" ] && grep -qiE 'payer|Billing_Account__c' "$x" && echo "PAYER FLOW $f: $(grep -oE '<(field|assignToReference|leftValueReference|elementReference)>[^<]*(ayer|Billing_Account)[^<]*' "$x" | sort -u | tr '\n' ' ' | cut -c1-600)"
done
echo "SAMPLE $(q "SELECT Name, Payer__c, Resolved_Payer_Name__c, Parent.Name FROM Account WHERE Payer__c = 'Parent-pay' LIMIT 3")"
echo "QUOTES $(q "SELECT Name, Account.Name, Resolved_Payer__r.Name, Overrided_Resolved_Payer__r.Name FROM Quote WHERE Resolved_Payer__c != null ORDER BY CreatedDate DESC LIMIT 3")"
echo "ORDERS $(q "SELECT OrderNumber, Account.Name, Billing_Account__r.Name FROM Order WHERE Billing_Account__c != null ORDER BY CreatedDate DESC LIMIT 3")"
