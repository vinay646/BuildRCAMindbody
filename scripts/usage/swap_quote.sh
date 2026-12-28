#!/usr/bin/env bash
# READ ONLY: swap quote 00001177
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[] | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR: " + .message) end'; }
echo "QUOTE $(q "SELECT Id, QuoteNumber, Status, CalculationStatus, AccountId, OpportunityId, StartDate__c, RLM_TermMonths__c, MB_Billing_Frequency__c, CreatedDate FROM Quote WHERE QuoteNumber='00001177'" 2>&1)"
echo "QUOTE2 $(q "SELECT Id, QuoteNumber, Status, CalculationStatus, AccountId, OpportunityId, CreatedDate, LastModifiedDate, LastModifiedBy.Name FROM Quote WHERE QuoteNumber='00001177'")"
echo "LINES $(q "SELECT Product2.ProductCode, Quantity, StartDate, EndDate, SubscriptionTerm, SubscriptionTermUnit, PricingTermUnit, PeriodBoundary, BillingFrequency, PricebookEntry.ProductSellingModel.Name, QuoteActionId, LastModifiedBy.Name, LastModifiedDate, CreatedDate FROM QuoteLineItem WHERE Quote.QuoteNumber='00001177' ORDER BY CreatedDate")"
echo "RTEL $(q "SELECT Name, PrimaryRecordId, ErrorMessage, CreatedDate FROM RevenueTransactionErrorLog WHERE CreatedDate = TODAY ORDER BY CreatedDate DESC LIMIT 5")"
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
for n in $(sf data query --use-tooling-api --query "SELECT Definition.DeveloperName FROM Flow WHERE Status='Active' AND ProcessType='AutoLaunchedFlow'" --target-org target --json | jq -r '.result.records[].Definition.DeveloperName'); do echo "Flow:$n"; done > list.txt
sf project retrieve start $(sed 's/^/--metadata /' list.txt | tr '\n' ' ') --target-org target >/dev/null 2>&1
echo "FLOWS SETTING TERM: $(grep -lE '<field>(SubscriptionTerm|EndDate)</field>|<assignToReference>\$Record\.(SubscriptionTerm|EndDate)</assignToReference>' force-app/main/default/flows/*.xml 2>/dev/null | xargs -n1 basename 2>/dev/null | tr '\n' ' ')"
for f in $(grep -lE '<field>(SubscriptionTerm|EndDate)</field>|<assignToReference>\$Record\.(SubscriptionTerm|EndDate)</assignToReference>' force-app/main/default/flows/*.xml 2>/dev/null); do
  python3 - "$f" <<'PY'
import sys,re
s=re.sub(r'<location[XY]>\d+</location[XY]>','',open(sys.argv[1]).read())
st=re.search(r'<start>.*?</start>',s,re.S)
print('FLOW', sys.argv[1].split('/')[-1], '| START', re.sub(r'\s+',' ',st.group(0))[:500] if st else '')
for m in re.finditer(r'<(inputAssignments|assignmentItems)>.*?</\1>',s,re.S):
    t=re.sub(r'\s+',' ',m.group(0))
    if re.search(r'SubscriptionTerm|EndDate',t): print('   SET', t[:300])
for m in re.finditer(r'<formulas>.*?</formulas>',s,re.S):
    t=re.sub(r'\s+',' ',m.group(0))
    if re.search(r'Term|EndDate',t): print('   FORMULA', t[:400])
PY
done
