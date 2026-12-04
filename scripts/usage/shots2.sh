#!/usr/bin/env bash
# Read-only: screenshots of ONE customer's chain (group where head office pays) for the management deck + the field values shown
set -uo pipefail
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
# pick: a posted invoice whose billing account is a head office with children that have it as payer, and an activated order with a quote
INV=$(q "SELECT Id, BillingAccountId, BillingAccount.Name, TotalAmountWithTax, DueDate, DocumentNumber FROM Invoice WHERE Status = 'Posted' AND BillingAccountId IN (SELECT Payer__c FROM Account WHERE Payer__c != null) ORDER BY TotalAmountWithTax DESC LIMIT 1" | jq -c '.[0]')
echo "INVOICE $INV"; HQ=$(echo "$INV" | jq -r .BillingAccountId); IID=$(echo "$INV" | jq -r .Id)
CH=$(q "SELECT Id, Name, ParentId, Parent.Name, Payer__c, Payer_Type__c FROM Account WHERE Payer__c = '$HQ' LIMIT 5"); echo "CHILDREN $CH"; CID=$(echo "$CH" | jq -r '.[0].Id')
ACCS=$(q "SELECT Id FROM Account WHERE Id = '$HQ' OR Payer__c = '$HQ' OR ParentId = '$HQ'" | jq -r '[.[].Id] | map("'"+.+"'") | join(",")')
ORD=$(q "SELECT Id, OrderNumber, QuoteId, AccountId, Account.Name, OpportunityId, TotalAmount, Status FROM Order WHERE Status = 'Activated' AND QuoteId != null AND AccountId IN ($ACCS) ORDER BY TotalAmount DESC LIMIT 1" | jq -c '.[0]')
echo "ORDER $ORD"; OID=$(echo "$ORD" | jq -r .Id); QID=$(echo "$ORD" | jq -r .QuoteId); OPP=$(echo "$ORD" | jq -r .OpportunityId); OACC=$(echo "$ORD" | jq -r .AccountId)
echo "QUOTE $(q "SELECT QuoteNumber, Name, Status, GrandTotal, TotalPrice, Subtotal, Discount, CurrencyIsoCode, Billing_Frequency__c, RLM_TermMonths__c, LineItemCount, MB_FX_Rate__c FROM Quote WHERE Id = '$QID'")"
echo "OPP $(q "SELECT Name, StageName, Amount, ARR__c, MRR__c, RLM_TermMonths__c, Location_count__c FROM Opportunity WHERE Id = '$OPP'")"
echo "LINES $(q "SELECT Id, Product2.Name, Quantity, ListPrice, UnitPrice, Subtotal, Discount, TotalPrice, NetUnitPrice, StartDate, EndDate, BillingFrequency FROM QuoteLineItem WHERE QuoteId = '$QID' ORDER BY TotalPrice DESC")"
QLI=$(q "SELECT Id FROM QuoteLineItem WHERE QuoteId = '$QID' ORDER BY Discount DESC NULLS LAST, TotalPrice DESC LIMIT 1" | jq -r '.[0].Id')
AST=$(q "SELECT Id, Name, Account.Name, LifecycleStartDate, LifecycleEndDate, RenewalTerm, RenewalTermUnit, CurrentMrr FROM Asset WHERE AccountId IN ($ACCS) AND CurrentQuantity > 0 ORDER BY CurrentMrr DESC NULLS LAST LIMIT 1"); echo "ASSET $AST"; AID=$(echo "$AST" | jq -r '.[0].Id')
CON=$(q "SELECT Id, ContractNumber, StartDate, EndDate, ContractTerm, Status FROM Contract WHERE AccountId IN ($ACCS) ORDER BY CreatedDate DESC LIMIT 1"); echo "CONTRACT $CON"; CTID=$(echo "$CON" | jq -r '.[0].Id // empty')
BS=$(q "SELECT Id, Name, Status, TotalAmount, BillingPeriodAmount, ReferenceEntity.Name, BillingTreatmentItem.Name FROM BillingSchedule WHERE ReferenceEntityId = '$OID' ORDER BY TotalAmount DESC LIMIT 1"); echo "BILLSCHED $BS"; BSID=$(echo "$BS" | jq -r '.[0].Id // empty')
[ -z "$BSID" ] && BSID=$(q "SELECT Id FROM BillingSchedule WHERE BillingAccountId = '$HQ' ORDER BY TotalAmount DESC LIMIT 1" | jq -r '.[0].Id // empty')
echo "INVLINES $(q "SELECT Name, Product.Name, Quantity, ChargeAmount, TaxAmount, LineAmount FROM InvoiceLine WHERE InvoiceId = '$IID' LIMIT 8" 2>/dev/null)"
jq -n --arg hq "$HQ" --arg c "$CID" --arg o "$OPP" --arg q "$QID" --arg l "$QLI" --arg or "$OID" --arg as "$AID" --arg ct "$CTID" --arg b "$BSID" --arg i "$IID" '[
 {name:"01_hq", path:"/lightning/r/Account/\($hq)/view"},
 {name:"02_hq_children", path:"/lightning/r/Account/\($hq)/related/ChildAccounts/view"},
 {name:"03_child_payer", path:"/lightning/r/Account/\($c)/view", scrollTo:"Hierarchy & Billing"},
 {name:"04_opportunity", path:"/lightning/r/Opportunity/\($o)/view"},
 {name:"05_quote", path:"/lightning/r/Quote/\($q)/view"},
 {name:"06_quote_lines_tab", path:"/lightning/r/Quote/\($q)/view", tab:"Quote Lines", wait:16000},
 {name:"07_quote_line", path:"/lightning/r/QuoteLineItem/\($l)/view"},
 {name:"08_order", path:"/lightning/r/Order/\($or)/view"},
 {name:"09_contract", path:"/lightning/r/Contract/\($ct)/view"},
 {name:"10_asset", path:"/lightning/r/Asset/\($as)/view"},
 {name:"11_asset_dates", path:"/lightning/r/Asset/\($as)/view", scrollTo:"Asset Status Info"},
 {name:"12_billing_schedule", path:"/lightning/r/BillingSchedule/\($b)/view"},
 {name:"13_invoice", path:"/lightning/r/Invoice/\($i)/view"},
 {name:"14_invoice_lines", path:"/lightning/r/Invoice/\($i)/view", tab:"Invoice Lines", wait:16000}
] | map(select(.path | test("/r/[A-Za-z]+//") | not))' > shots.json
jq -c '.[] | [.name, .path]' shots.json
FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url')
T=$(mktemp -d); (cd $T && npm init -y >/dev/null && npm i playwright@1.49.1 >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1); echo "playwright ready: $?"
cp scripts/shots/shoot.mjs shots.json $T/; (cd $T && FRONTDOOR="$FRONT" node shoot.mjs); rm -rf shots; mkdir -p shots; cp $T/shots/*.png shots/ 2>/dev/null; ls shots
