#!/usr/bin/env bash
# CREATES test data in dev: payer hierarchy test. Corporate (Self-Pay) > A, B, C (Parent-Pay) + Region (Self-Pay) > D, E (Parent-Pay), F (Self-Pay).
# Orders for A, B, D, F and Region; checks arrangements, invoices (A+B together), then Region -> Parent-Pay cascade.
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end)'; }
mk() { sf api request rest "$API/sobjects/$1" --method POST --header "Sforce-Duplicate-Rule-Header: allowSave=true" --body "$2" --target-org target 2>&1 | tee mk.json | jq -r '.id // empty'; }
S=$(date -u +%m%d%H%M); D=$(date -u +%Y-%m-%d); E=$(date -u -d '+1 year -1 day' +%Y-%m-%d)
acc() { # name level payer parent
  jq -nc --arg n "Tree $1 $S" --arg l "$2" --arg p "$3" --arg par "$4" '{Name:$n, CurrencyIsoCode:"USD", Account_Level__c:$l, Payer_Type__c:$p, BillingStreet:"1 Tree St", BillingCity:"Austin", BillingState:"Texas", BillingPostalCode:"73301", BillingCountry:"United States", ShippingStreet:"1 Tree St", ShippingCity:"Austin", ShippingState:"Texas", ShippingPostalCode:"73301", ShippingCountry:"United States"} + (if $par == "" then {} else {ParentId:$par} end)' | { read -r b; mk Account "$b"; }; }
con() { mk Contact "$(jq -nc --arg a "$1" --arg n "$2" --arg s "$S" '{FirstName:"Bill", LastName:($n + $s), Email:("tree" + $s + $n + "@example.org"), AccountId:$a}')"; }
CORP=$(acc Corporate Corporate Self-Pay ""); [ -z "$CORP" ] && { echo "corp error $(head -c 300 mk.json)"; exit 1; }
A=$(acc "Location A" Location Parent-Pay $CORP); B=$(acc "Location B" Location Parent-Pay $CORP); C=$(acc "Location C" Location Parent-Pay $CORP)
REG=$(acc Region Region Self-Pay $CORP); [ -z "$REG" ] && echo "region error $(head -c 300 mk.json)"
DD=$(acc "Location D" Location Parent-Pay $REG); EE=$(acc "Location E" Location Parent-Pay $REG); F=$(acc "Location F" Location Self-Pay $REG)
CC=$(con $CORP Corp); RC=$(con $REG Region); FC=$(con $F LocF)
sleep 10
echo "== HIERARCHY $(q "SELECT Name, Payer_Type__c, Parent.Name, Resolved_Payer__r.Name FROM Account WHERE Name LIKE 'Tree % $S' ORDER BY Name" | jq -c '[.[] | [.Name, .Payer_Type__c, .Parent.Name, (.Resolved_Payer__r.Name // "itself")]]')"
PB=$(q "SELECT Pricebook2Id FROM PricebookEntry WHERE Product2.ProductCode = 'MB-ACC' AND CurrencyIsoCode = 'USD' AND IsActive = true AND Pricebook2.Name LIKE 'North America%' LIMIT 1" | jq -r '.[0].Pricebook2Id')
PBE=$(q "SELECT Id, Product2Id FROM PricebookEntry WHERE Product2.ProductCode = 'MB-ACC' AND Pricebook2Id = '$PB' AND CurrencyIsoCode = 'USD' AND IsActive = true AND ProductSellingModel.Name = 'Term Monthly' LIMIT 1" | jq -c '.[0]')
LE=$(q "SELECT Id FROM LegalEntity WHERE Name = 'Default Legal Entity - US'" | jq -r '.[0].Id'); BT=$(q "SELECT Id FROM BillingTreatment WHERE Name = 'Mindbody - US - Advance'" | jq -r '.[0].Id')
order() { # account billToContact
  OPP=$(sf data create record --sobject Opportunity --values "Name='Tree order $S' AccountId=$1 StageName=Prospecting CloseDate=$D Pricebook2Id=$PB CurrencyIsoCode=USD" --target-org target --json | jq -r '.result.id')
  BODY=$(jq -nc --arg opp "$OPP" --arg pb "$PB" --arg con "$2" --arg d "$D" --arg e "$E" --arg le "$LE" --arg bt "$BT" --argjson p "$PBE" '{pricingPref:"System", catalogRatesPref:"Skip", configurationPref:{configurationMethod:"Skip"}, taxPref:"Skip", graph:{graphId:"g", records:[
   {referenceId:"q1", record:{attributes:{type:"Quote", method:"POST"}, Name:"Tree test", OpportunityId:$opp, Pricebook2Id:$pb, BillToContactId:$con, LegalEntityId:$le, StartDate:$d, RLM_TermMonths__c:12}},
   {referenceId:"l1", record:{attributes:{type:"QuoteLineItem", method:"POST"}, QuoteId:"@{q1.id}", Product2Id:$p.Product2Id, PricebookEntryId:$p.Id, Quantity:1, StartDate:$d, EndDate:$e, BillingFrequency:"Monthly", PeriodBoundary:"Anniversary", LegalEntityId:$le, BillingTreatmentId:$bt}}]}}')
  sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "$BODY" --target-org target >/dev/null 2>&1
  sleep 8; QT=$(q "SELECT Id FROM Quote WHERE OpportunityId = '$OPP'" | jq -r '.[0].Id')
  echo "order for $1: $(sf api request rest "$API/actions/standard/createOrderFromQuote" --method POST --body "{\"inputs\":[{\"quoteRecordId\":\"$QT\"}]}" --target-org target 2>&1 | jq -c '.[0].isSuccess')"
}
order $A $CC; order $B $CC; order $DD $RC; order $F $FC; order $REG $RC
ORDERERS="'$A','$B','$DD','$F','$REG'"
for _ in $(seq 1 20); do sleep 20; n=$(q "SELECT COUNT(Id) n FROM Order WHERE AccountId IN ($ORDERERS) AND Status = 'Activated'" | jq -r '.[0].n'); [ "$n" = 5 ] && break; done; echo "activated orders: $n of 5"
grp() { q "SELECT Id, BillingAccount.Name, BillingArrangement.Name FROM BillingScheduleGroup WHERE BillingAccountId IN ($ORDERERS) ORDER BY BillingAccount.Name" | jq -c '[.[] | [.BillingAccount.Name, (.BillingArrangement.Name // "none (standard)")]]'; }
for _ in $(seq 1 12); do sleep 15; G=$(grp); [ "$(echo "$G" | grep -o 'Bill to' | wc -l)" -ge 3 ] && break; done
echo "== GROUPS AFTER ACTIVATION $G"
echo "== ARRANGEMENTS $(q "SELECT BillingArrangement.Name, BillingArrangement.Status, BillingPercentage FROM BillingArrangementLine WHERE AccountId IN ('$CORP','$REG')" | jq -c '[.[] | [.BillingArrangement.Name, .BillingArrangement.Status, .BillingPercentage]]')"
echo "== PAYER BILLING ACCOUNTS $(q "SELECT Name, BillToContact.Name FROM BillingAccount WHERE AccountId IN ('$CORP','$REG')" | jq -c '[.[] | [.Name, .BillToContact.Name]]')"
BS=$(q "SELECT Id FROM BillingSchedule WHERE BillingAccountId IN ($ORDERERS)" | jq -c '[.[].Id]')
echo "GENERATE ALL 5 TOGETHER $(sf api request rest "$API/commerce/invoicing/invoices/collection/actions/generate" --method POST --body "{\"billingScheduleIds\":$BS,\"action\":\"Draft\",\"invoiceDate\":\"$D\",\"targetDate\":\"$D\"}" --target-org target 2>&1 | jq -c '{success, e: (.errors[0].message // "")[0:150]}')"
sleep 75
echo "== INVOICES $(q "SELECT DocumentNumber, BillingAccount.Name, BillingArrangement.Name, TotalAmount, (SELECT Id FROM InvoiceLines) FROM Invoice WHERE Id IN (SELECT InvoiceId FROM InvoiceLine WHERE BillingSchedule.BillingAccountId IN ($ORDERERS)) ORDER BY BillingAccount.Name" | jq -c '[.[] | [.DocumentNumber, .BillingAccount.Name, (.BillingArrangement.Name // "none"), .TotalAmount, (.InvoiceLines.records | length)]]')"
echo "== CASCADE: Region -> Parent-Pay"
sf data update record --sobject Account --record-id $REG --values "Payer_Type__c=Parent-Pay" --target-org target --json | jq -c '{status, message}'
sleep 75
echo "HIERARCHY NOW $(q "SELECT Name, Payer_Type__c, Resolved_Payer__r.Name FROM Account WHERE Name LIKE 'Tree % $S' ORDER BY Name" | jq -c '[.[] | [.Name, .Payer_Type__c, (.Resolved_Payer__r.Name // "itself")]]')"
echo "GROUPS AFTER CASCADE $(grp)"
echo "FLOW ERRORS $(q "SELECT ErrorMessage FROM FlowInterviewLog WHERE CreatedDate = TODAY AND InterviewStatus = 'Error' LIMIT 3")"
