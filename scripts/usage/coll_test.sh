#!/usr/bin/env bash
# CHANGES the org: runs an on-demand copy of MB Collections - Create Plans twice (idempotency), shows what it created, then deletes the copy
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
c() { echo "plans=$(q "SELECT COUNT(Id) c FROM CollectionPlan" | jq '.[0].c') open=$(q "SELECT COUNT(Id) c FROM CollectionPlan WHERE IsClosed = false" | jq '.[0].c') items=$(q "SELECT COUNT(Id) c FROM CollectionPlanItem" | jq '.[0].c') tasks=$(q "SELECT COUNT(Id) c FROM Task WHERE Subject = 'Collections: add the billing contact'" | jq '.[0].c')"; }
echo "INVOICES $(q "SELECT InvoiceNumber, BillingAccount.Name, Balance, DueDate, DaysInvoiceOverdue, BillToContactId FROM Invoice WHERE Status = 'Posted' AND Balance > 0 AND DueDate <= NEXT_N_DAYS:5")"
echo "BEFORE $(c)"
T=$(mktemp -d); mkdir -p $T/f/main/default/flows; F=$T/f/main/default/flows/MB_Collections_Create_Plans_Test.flow-meta.xml
python3 scripts/usage/py/gen_collections_flow.py "$(sf org display user --target-org target --json | jq -r '.result.email // "admin@example.com"')" $F
python3 - "$F" <<'P'
import sys,re; p=sys.argv[1]; s=open(p).read()
s=re.sub(r'<schedule>.*?</schedule><triggerType>Scheduled</triggerType>','',s); s=s.replace('<label>MB Collections - Create Plans</label>','<label>MB Collections - Create Plans (test copy)</label>'); open(p,'w').write(s)
P
echo "DEPLOY $(sf project deploy start --source-dir $T/f --target-org target --wait 20 --json 2>&1 | jq -c '{s: .result.status, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}')"
for run in 1 2; do echo "RUN$run $(sf api request rest "$API/actions/custom/flow/MB_Collections_Create_Plans_Test" --method POST --body '{"inputs":[{}]}' --target-org target 2>&1 | jq -c '[.[]? | {isSuccess, errors}]')"; sleep 5; echo "AFTER$run $(c)"; done
echo "NEWPLANS $(q "SELECT Name, Account.Name, Contact.Name, Duedate, OverdueRiskIndicator, CreatedDate FROM CollectionPlan WHERE CreatedDate = TODAY")"
echo "NEWITEMS $(q "SELECT CollectionPlan.Name, Invoice.InvoiceNumber FROM CollectionPlanItem WHERE CreatedDate = TODAY")"
echo "NEWTASKS $(q "SELECT What.Name, Owner.Name, Description FROM Task WHERE Subject = 'Collections: add the billing contact' AND CreatedDate = TODAY")"
echo "RISK $(q "SELECT Name, Account.Name, OverdueRiskIndicator FROM CollectionPlan WHERE IsClosed = false AND LastModifiedDate = TODAY")"
mkdir -p $T/d; cat > $T/d/package.xml <<X
<?xml version="1.0" encoding="UTF-8"?><Package xmlns="http://soap.sforce.com/2006/04/metadata"><version>62.0</version></Package>
X
cat > $T/d/destructiveChanges.xml <<X
<?xml version="1.0" encoding="UTF-8"?><Package xmlns="http://soap.sforce.com/2006/04/metadata"><types><members>MB_Collections_Create_Plans_Test</members><name>Flow</name></types><version>62.0</version></Package>
X
echo "REMOVE_COPY $(sf project deploy start --metadata-dir $T/d --target-org target --wait 20 --json 2>&1 | jq -c '{s: .result.status, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}')"
