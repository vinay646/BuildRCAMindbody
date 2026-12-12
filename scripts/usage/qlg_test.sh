#!/usr/bin/env bash
# CHANGES QA (test data): quote with location groups and mixed tiers -> order -> activation; checks location on every record
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --header "Sforce-Duplicate-Rule-Header: allowSave=true" --target-org target 2>&1; }
echo "== 1. hierarchy (new): corporate -> region -> franchisee -> 2 locations"
AD=$(rest GET /sobjects/Account/describe)
pickv() { echo "$AD" | jq -r --arg f "$1" --arg w "$2" '[.fields[] | select(.name==$f) | .picklistValues[] | select(.active) | .value] as $v | (($v | map(select(ascii_downcase | contains($w|ascii_downcase))) | .[0]) // $v[0] // empty)'; }
SELF=$(pickv Payer__c self); PARENT=$(pickv Payer__c parent); VERT=$(pickv Vertical__c fitness); REG=$(pickv Region__c na)
ST=$(date -u +%m%d%H%M)
mk() { jq -nc --arg n "$1" --arg l "$2" --arg p "$3" --arg par "$4" --arg v "$VERT" --arg r "$REG" --arg st "$5" '{Name:$n, CurrencyIsoCode:"USD", Account_Level__c:$l, Payer__c:$p, Vertical__c:$v, Region__c:$r, BillingStreet:$st, BillingCity:"Austin", BillingState:"Texas", BillingPostalCode:"73301", BillingCountry:"United States", ShippingStreet:$st, ShippingCity:"Austin", ShippingState:"Texas", ShippingPostalCode:"73301", ShippingCountry:"United States"} + (if $par != "" then {ParentId:$par} else {} end)' | { read -r B; OUT=$(rest POST /sobjects/Account "$B"); ID=$(echo "$OUT" | jq -r 'if type=="object" then (.id // "") else "" end' 2>/dev/null); [ -z "$ID" ] && echo "ACCOUNT ERROR $1: $(echo "$OUT" | tr -d '\n' | head -c 400)" >&2; echo "$ID"; }; }
R=$(mk "Groups Test Corp $ST" Corporate "$SELF" "" "1 Corp Way"); RG=$(mk "Groups Test Region $ST" Region "$PARENT" "$R" "2 Region Way"); FR=$(mk "Groups Test Franchise $ST" Franchisee "$PARENT" "$RG" "3 Franchise Way")
L1=$(mk "Groups Test Downtown $ST" Location "$PARENT" "$FR" "10 Downtown St"); L2=$(mk "Groups Test Uptown $ST" Location "$PARENT" "$FR" "20 Uptown Ave")
echo "root=$R region=$RG franchise=$FR loc1=$L1 loc2=$L2"
sleep 20
echo "LOCATIONS $(q "SELECT Id, Name, Root_Account__c, Resolved_Payer_Id__c FROM Account WHERE Id IN ('$L1','$L2')")"
N1="Groups Test Downtown $ST"; N2="Groups Test Uptown $ST"
S1=$(q "SELECT Id FROM ContactPointAddress WHERE ParentId='$L1' AND AddressType IN ('Shipping','Both') LIMIT 1" | jq -r '.[0].Id // empty'); S2=$(q "SELECT Id FROM ContactPointAddress WHERE ParentId='$L2' AND AddressType IN ('Shipping','Both') LIMIT 1" | jq -r '.[0].Id // empty')
echo "shipto1=$S1 shipto2=$S2"
CON=$(q "SELECT Id FROM Contact WHERE AccountId='$R' AND Billing_contact__c = true LIMIT 1" | jq -r '.[0].Id // empty')
[ -z "$CON" ] && CON=$(sf data create record --sobject Contact --values "FirstName=Groups LastName=Billing Email=groups.billing@example.com AccountId=$R Billing_contact__c=true" --target-org target --json | jq -r '.result.id')
PB=$(q "SELECT Id FROM Pricebook2 WHERE Name='North America & Asia (USD)'" | jq -r '.[0].Id')
pbe() { q "SELECT Id, Product2Id FROM PricebookEntry WHERE Product2.ProductCode='$1' AND Pricebook2Id='$PB' AND CurrencyIsoCode='USD' AND IsActive=true AND ProductSellingModel.Name='Term Monthly' LIMIT 1" | jq -c '.[0]'; }
ULT=$(pbe MB-ULT); ACC=$(pbe MB-ACC); echo "ULT=$ULT ACC=$ACC"
echo "== 2. quote with 2 location groups (Ultimate at $N1, Accelerate at $N2)"
OPP=$(sf data create record --sobject Opportunity --values "Name='Location Groups Test' AccountId=$R StageName=Prospecting CloseDate=$(date -u +%Y-%m-%d) Pricebook2Id=$PB CurrencyIsoCode=USD" --target-org target --json | jq -r '.result.id // .message'); echo "opp=$OPP"
D=$(date -u +%Y-%m-%d); E=$(date -u -d '+1 year -1 day' +%Y-%m-%d)
BODY=$(jq -nc --arg opp "$OPP" --arg pb "$PB" --arg con "$CON" --arg d "$D" --arg e "$E" --arg l1 "$L1" --arg l2 "$L2" --arg n1 "$N1" --arg n2 "$N2" --arg s1 "$S1" --arg s2 "$S2" --argjson u "$ULT" --argjson a "$ACC" '{
  pricingPref: "System", configurationPref: {configurationMethod: "Skip"}, taxPref: "Skip",
  graph: {graphId: "qlg", records: [
    {referenceId: "q1", record: {attributes: {type: "Quote", method: "POST"}, Name: "Location Groups Test", Location_count__c: 2, OpportunityId: $opp, Pricebook2Id: $pb, BillToContactId: $con}},
    {referenceId: "g1", record: ({attributes: {type: "QuoteLineGroup", method: "POST"}, QuoteId: "@{q1.id}", Name: $n1, SortOrder: 1, Location_Account__c: $l1} + (if $s1 != "" then {Ship_To_Address__c: $s1} else {} end))},
    {referenceId: "g2", record: ({attributes: {type: "QuoteLineGroup", method: "POST"}, QuoteId: "@{q1.id}", Name: $n2, SortOrder: 2, Location_Account__c: $l2} + (if $s2 != "" then {Ship_To_Address__c: $s2} else {} end))},
    {referenceId: "l1", record: {attributes: {type: "QuoteLineItem", method: "POST"}, QuoteId: "@{q1.id}", QuoteLineGroupId: "@{g1.id}", Product2Id: $u.Product2Id, PricebookEntryId: $u.Id, Quantity: 1, StartDate: $d, EndDate: $e, PeriodBoundary: "Anniversary", BillingFrequency: "Monthly"}},
    {referenceId: "l2", record: {attributes: {type: "QuoteLineItem", method: "POST"}, QuoteId: "@{q1.id}", QuoteLineGroupId: "@{g2.id}", Product2Id: $a.Product2Id, PricebookEntryId: $a.Id, Quantity: 1, StartDate: $d, EndDate: $e, PeriodBoundary: "Anniversary", BillingFrequency: "Monthly"}}]}}')
echo "PLACE $(rest POST /connect/rev/sales-transaction/actions/place "$BODY" | tr -d '\n' | head -c 700)"
QUOTE=$(q "SELECT Id FROM Quote WHERE OpportunityId='$OPP' LIMIT 1" | jq -r '.[0].Id // empty'); echo "quote=$QUOTE"; [ -z "$QUOTE" ] && exit 0
sleep 5
echo "GROUPS $(q "SELECT Name, SortOrder, Location_Account__r.Name, Ship_To_Address__c, SummarySubtotal FROM QuoteLineGroup WHERE QuoteId='$QUOTE'")"
echo "LINES $(q "SELECT Product2.ProductCode, QuoteLineGroup.Name, Location_Account__r.Name, NetTotalPrice FROM QuoteLineItem WHERE QuoteId='$QUOTE'")"
echo "== 3. negative: second plan in the first group"
NEG=$(jq -nc --arg q "$QUOTE" --argjson a "$ACC" --arg d "$D" --arg e "$E" --arg g "$(q "SELECT Id FROM QuoteLineGroup WHERE QuoteId='$QUOTE' AND SortOrder=1" | jq -r '.[0].Id')" '{pricingPref: "System", configurationPref: {configurationMethod: "Skip"}, taxPref: "Skip", graph: {graphId: "neg", records: [{referenceId: "n1", record: {attributes: {type: "QuoteLineItem", method: "POST"}, QuoteId: $q, QuoteLineGroupId: $g, Product2Id: $a.Product2Id, PricebookEntryId: $a.Id, Quantity: 1, StartDate: $d, EndDate: $e, PeriodBoundary: "Anniversary", BillingFrequency: "Monthly"}}]}}')
echo "NEG $(rest POST /connect/rev/sales-transaction/actions/place "$NEG" | tr -d '\n' | head -c 700)"
echo "LINES AFTER NEG $(q "SELECT COUNT(Id) n FROM QuoteLineItem WHERE QuoteId='$QUOTE'")"
echo "== 4. order and activation"
echo "ORDER $(rest POST /actions/standard/createOrderFromQuote "{\"inputs\":[{\"quoteRecordId\":\"$QUOTE\"}]}" | tr -d '\n' | head -c 400)"
sleep 15
ORDERS=$(q "SELECT Id, OrderNumber FROM Order WHERE QuoteId='$QUOTE'"); echo "ORDERS $ORDERS"
for O in $(echo "$ORDERS" | jq -r '.[].Id'); do
  sf data update record --sobject Order --record-id $O --values "Billing_Account__c=$R" --target-org target --json | jq -c '{status, message}'
  sf data update record --sobject Order --record-id $O --values "Status=Activated" --target-org target --json | jq -c '{status, message}'
done
sleep 120
for O in $(echo "$ORDERS" | jq -r '.[].Id'); do
  echo "OIG $O $(q "SELECT Name, SortOrder, Location_Account__r.Name, Ship_To_Address__c FROM OrderItemGroup WHERE OrderId='$O'")"
  echo "OI $(q "SELECT Product2.ProductCode, OrderItemGroup.Name, Location_Account__r.Name FROM OrderItem WHERE OrderId='$O'")"
  echo "BS $(q "SELECT BillingScheduleNumber, Location_Account__r.Name, Status FROM BillingSchedule WHERE ReferenceEntityId='$O'")"
done
echo "ASSETS $(q "SELECT Name, Product2.ProductCode, Location_Account__r.Name, Street, City FROM Asset WHERE AccountId='$R' AND CreatedDate = TODAY")"
echo "IDS root=$R quote=$QUOTE opp=$OPP"
