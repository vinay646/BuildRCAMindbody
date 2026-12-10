#!/usr/bin/env bash
# QA: add the missing Term Monthly Product Usage Resource Policy for MB-SMS (clone of the Evergreen Monthly one),
# then test: new account -> opportunity -> quote with MB-SMS (Term Monthly) -> order -> activate -> check rate copied.
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1; }
TERM_PSM=0jPi80000000nIVEAY
echo "===== 1. policy"
OLD=$(q "SELECT Id FROM ProductUsageResourcePolicy WHERE ProductUsageResource.Product.ProductCode='MB-SMS' AND ProductSellingModel.Name='Evergreen Monthly'" | jq -r '.[0].Id')
HAVE=$(q "SELECT Id FROM ProductUsageResourcePolicy WHERE ProductUsageResource.Product.ProductCode='MB-SMS' AND ProductSellingModelId='$TERM_PSM'" | jq -r '.[0].Id // empty')
if [ -z "$HAVE" ]; then
  CREATEABLE=$(rest GET /sobjects/ProductUsageResourcePolicy/describe | jq -c '[.fields[] | select(.createable) | .name]')
  REC=$(rest GET /sobjects/ProductUsageResourcePolicy/$OLD | jq -c --argjson c "$CREATEABLE" --arg psm $TERM_PSM 'with_entries(select(.key as $k | $c | index($k))) | with_entries(select(.value != null)) | .ProductSellingModelId = $psm | del(.OwnerId)')
  echo "NEW REC $REC"
  rest POST /sobjects/ProductUsageResourcePolicy "$REC" | tr -d '\n' | head -c 600; echo
fi
echo "SMS POLICIES $(q "SELECT Id, ProductSellingModel.Name, UsageAggregationPolicy.Name, RatingFrequencyPolicy.Name, UsageOveragePolicy.Name FROM ProductUsageResourcePolicy WHERE ProductUsageResource.Product.ProductCode='MB-SMS'")"
[ "${DEPLOY_PATH#*:}" = "policy-only" ] && exit 0
echo "===== 2. test order"
PB=$(q "SELECT Id FROM Pricebook2 WHERE Name='North America & Asia (USD)'" | jq -r '.[0].Id')
PROD=$(q "SELECT Id FROM Product2 WHERE ProductCode='MB-SMS'" | jq -r '.[0].Id')
PBE=$(q "SELECT Id FROM PricebookEntry WHERE Product2Id='$PROD' AND Pricebook2Id='$PB' AND CurrencyIsoCode='USD' AND ProductSellingModelId='$TERM_PSM' AND IsActive=true LIMIT 1" | jq -r '.[0].Id // empty')
echo "pb=$PB prod=$PROD pbe=$PBE"; [ -z "$PBE" ] && { echo "no Term Monthly USD price book entry for MB-SMS"; exit 0; }
STAMP=$(date -u +%m%d-%H%M)
AD=$(rest GET /sobjects/Account/describe)
pickv() { echo "$AD" | jq -r --arg f "$1" --arg w "$2" '[.fields[] | select(.name==$f) | .picklistValues[] | select(.active) | .value] as $v | (($v | map(select(ascii_downcase | contains($w|ascii_downcase))) | .[0]) // $v[0] // empty)'; }
VERT=$(pickv Vertical__c fitness); PAYV=$(pickv Payer__c self); LVL=$(pickv Account_Level__c corporate); REG=$(pickv MB_Region__c na)
echo "vertical=$VERT payer=$PAYV level=$LVL region=$REG"
ACCBODY=$(jq -nc --arg n "Usage Rate Test $STAMP" --arg v "$VERT" --arg p "$PAYV" --arg l "$LVL" --arg r "$REG" '{Name:$n, CurrencyIsoCode:"USD", BillingStreet:"1 Test Way", BillingCity:"Irvine", BillingState:"California", BillingPostalCode:"92618", BillingCountry:"United States", ShippingStreet:"1 Test Way", ShippingCity:"Irvine", ShippingState:"California", ShippingPostalCode:"92618", ShippingCountry:"United States"} + (if $v!="" then {Vertical__c:$v} else {} end) + (if $p!="" then {Payer__c:$p} else {} end) + (if $l!="" then {Account_Level__c:$l} else {} end) + (if $r!="" then {MB_Region__c:$r} else {} end)')
AR=$(rest POST /sobjects/Account "$ACCBODY"); echo "ACCOUNT RESPONSE $(echo "$AR" | tr -d '\n' | head -c 600)"
ACC=$(echo "$AR" | jq -r 'if type=="object" then (.id // "") else "" end' 2>/dev/null)
echo "account=$ACC"; case "$ACC" in 001*) ;; *) exit 0;; esac
CON=$(sf data create record --sobject Contact --values "FirstName=Usage LastName=RateTest Email=usage.ratetest@example.com AccountId=$ACC Billing_contact__c=true" --target-org target --json | jq -r '.result.id // .message')
OPP=$(sf data create record --sobject Opportunity --values "Name='Usage Rate Test $STAMP' AccountId=$ACC StageName=Prospecting CloseDate=$(date -u +%Y-%m-%d) Pricebook2Id=$PB CurrencyIsoCode=USD" --target-org target --json | jq -r '.result.id // .message')
echo "contact=$CON opp=$OPP"
TODAY=$(date -u +%Y-%m-%d); END=$(date -u -d '+1 year -1 day' +%Y-%m-%d)
BODY=$(jq -nc --arg opp "$OPP" --arg pb "$PB" --arg prod "$PROD" --arg pbe "$PBE" --arg d "$TODAY" --arg e "$END" --arg con "$CON" '{
  pricingPref: "System", configurationPref: {configurationMethod: "Skip"}, taxPref: "Skip",
  graph: {graphId: "ratetest", records: [
    {referenceId: "q1", record: {attributes: {type: "Quote", method: "POST"}, Name: "Usage Rate Test", OpportunityId: $opp, Pricebook2Id: $pb, BillToContactId: $con,
      BillingStreet: "1 Test Way", BillingCity: "Irvine", BillingState: "California", BillingPostalCode: "92618", BillingCountry: "United States",
      ShippingStreet: "1 Test Way", ShippingCity: "Irvine", ShippingState: "California", ShippingPostalCode: "92618", ShippingCountry: "United States"}},
    {referenceId: "l1", record: {attributes: {type: "QuoteLineItem", method: "POST"}, QuoteId: "@{q1.id}", Product2Id: $prod,
      PricebookEntryId: $pbe, Quantity: 1, StartDate: $d, EndDate: $e, PeriodBoundary: "Anniversary", BillingFrequency: "Monthly"}}]}}')
rest POST /connect/rev/sales-transaction/actions/place "$BODY" | tr -d '\n' | head -c 800; echo
QUOTE=$(q "SELECT Id FROM Quote WHERE OpportunityId='$OPP' ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].Id // empty'); echo "quote=$QUOTE"; [ -z "$QUOTE" ] && exit 0
sleep 10
echo "QLRCE $(q "SELECT RateCardEntryId FROM QuoteLineRateCardEntry WHERE QuoteLineItem.QuoteId='$QUOTE'")"
rest POST /actions/standard/createOrderFromQuote "{\"inputs\":[{\"quoteRecordId\":\"$QUOTE\"}]}" | tr -d '\n' | head -c 500; echo
sleep 15
OID=$(q "SELECT Id FROM Order WHERE AccountId='$ACC' ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].Id // empty'); echo "order=$OID"; [ -z "$OID" ] && exit 0
echo "OIRCE BEFORE ACTIVATION $(q "SELECT RateCardEntryId FROM OrderItemRateCardEntry WHERE OrderItem.OrderId='$OID'")"
sf data update record --sobject Order --record-id "$OID" --values "Status=Activated" --target-org target --json | jq -c '{status, message}'
sleep 75
echo "ORDER $(q "SELECT OrderNumber, Status FROM Order WHERE Id='$OID'")"
echo "OIRCE $(q "SELECT RateCardEntryId FROM OrderItemRateCardEntry WHERE OrderItem.OrderId='$OID'")"
echo "ASSETS $(q "SELECT Id, Name, Product2.ProductCode FROM Asset WHERE AccountId='$ACC'")"
echo "ARCE $(q "SELECT Name, RateCardEntryId, RateUnitOfMeasure.Name FROM AssetRateCardEntry WHERE Asset.AccountId='$ACC'")"
echo "BINDINGS $(q "SELECT UsageResource.Code, UsageAggregationPolicy.Name, RatingFrequencyPolicy.Name, UsageOveragePolicy.Name FROM BindingObjUsageRsrcPlcy WHERE BindingObjectId IN (SELECT Id FROM Asset WHERE AccountId='$ACC')")"
echo "UEA $(q "SELECT Name, BillingPeriodStartDateTime, BillingPeriodEndDateTime FROM UsageEntitlementAccount WHERE AccountId='$ACC'")"
