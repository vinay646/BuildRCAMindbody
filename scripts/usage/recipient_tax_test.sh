#!/usr/bin/env bash
# CHANGES QA (new test quote, Groups Test Corp): line recipients with location service addresses -> does standard tax use them per line?
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1; }
echo "RECIPIENT TYPES $(sf sobject describe --sobject QuoteLineItemRecipient --target-org target --json | jq -c '[.result.fields[] | select(.name=="RecipientType") | .picklistValues[].value]')"
R=001i800000DPZcbAAH; L1=001i800000DPUcxAAH; L2=001i800000DObOlAAL
PB=$(q "SELECT Id FROM Pricebook2 WHERE Name='North America & Asia (USD)'" | jq -r '.[0].Id')
CON=$(q "SELECT Id FROM Contact WHERE AccountId='$R' AND Billing_contact__c = true LIMIT 1" | jq -r '.[0].Id // empty')
OPP=$(sf data create record --sobject Opportunity --values "Name='Recipient Tax Test' AccountId=$R StageName=Prospecting CloseDate=$(date -u +%Y-%m-%d) Pricebook2Id=$PB CurrencyIsoCode=USD" --target-org target --json | jq -r '.result.id // .message')
QUOTE=$(rest POST /sobjects/Quote "{\"Name\":\"Recipient Tax Test\",\"OpportunityId\":\"$OPP\",\"Pricebook2Id\":\"$PB\",\"BillToContactId\":\"$CON\",\"RLM_TermMonths__c\":12,\"StartDate\":\"$(date -u +%Y-%m-%d)\",\"Location_count__c\":2}" | jq -r '.id // empty'); echo "QUOTE $QUOTE OPP $OPP"
[ -z "$QUOTE" ] && exit 0
for G in "1:$L1:Groups Test Downtown 12120545" "2:$L2:Groups Test Uptown 12120545"; do IFS=: read SO LA NM <<< "$G"
  S=$(q "SELECT Id FROM ContactPointAddress WHERE ParentId='$LA' AND AddressType IN ('Shipping','Both') LIMIT 1" | jq -r '.[0].Id // empty')
  rest POST /sobjects/QuoteLineGroup "{\"QuoteId\":\"$QUOTE\",\"Name\":\"$NM\",\"SortOrder\":$SO,\"Location_Account__c\":\"$LA\",\"Ship_To_Address__c\":\"$S\"}" >/dev/null
done
sed -e "s/QUOTE_ID/$QUOTE/" -e "s/PLANS/'$L1:MB-ACC'/" scripts/usage/apex/qlg_plans_run.apex > /tmp/run.apex; ./scripts/run-apex.sh /tmp/run.apex "plans"
G2=$(q "SELECT Id FROM QuoteLineGroup WHERE QuoteId='$QUOTE' AND SortOrder=2" | jq -r '.[0].Id')
DCV=$(q "SELECT Id, Product2Id FROM PricebookEntry WHERE Product2.ProductCode='MB-DCV' AND Pricebook2Id='$PB' AND CurrencyIsoCode='USD' AND IsActive=true LIMIT 1" | jq -c '.[0]')
BD=$(jq -nc --arg q "$QUOTE" --arg g "$G2" --argjson p "$DCV" '{pricingPref:"Force", configurationPref:{configurationMethod:"System", configurationOptions:{addDefaultConfiguration:true, executeConfigurationRules:true, validateProductCatalog:true, validateAmendRenewCancel:true}}, graph:{graphId:"dcv", records:[{referenceId:"q1", record:{attributes:{type:"Quote", method:"PATCH", id:$q}}},{referenceId:"l1", record:{attributes:{type:"QuoteLineItem", method:"POST"}, QuoteId:$q, QuoteLineGroupId:$g, Product2Id:$p.Product2Id, PricebookEntryId:$p.Id, Quantity:1, StartDate:(now|strftime("%Y-%m-%d"))}}]}}')
rest POST /connect/rev/sales-transaction/actions/place "$BD" >/dev/null
sleep 5
echo "TAX BEFORE $(q "SELECT QuoteLineGroup.Name, Product2.ProductCode, TotalTaxAmount FROM QuoteLineItem WHERE QuoteId='$QUOTE' AND Product2.ProductCode IN ('MB-ACC','MB-DCV')") QUOTE $(q "SELECT ShippingState, TotalTaxAmount FROM Quote WHERE Id='$QUOTE'")"
# recipients per location from the location's Ship-To address
for LA in $L1 $L2; do
  C=$(q "SELECT Street, City, State, PostalCode, Country FROM ContactPointAddress WHERE ParentId='$LA' AND AddressType IN ('Shipping','Both') LIMIT 1" | jq -c '.[0]')
  N=$(q "SELECT Name FROM Account WHERE Id='$LA'" | jq -r '.[0].Name')
  RB=$(jq -nc --arg q "$QUOTE" --arg n "$N" --arg a "$LA" --argjson c "$C" '{QuoteId:$q, Name:$n, ServiceAccountId:$a, ServiceStreet:$c.Street, ServiceCity:$c.City, ServiceState:$c.State, ServicePostalCode:$c.PostalCode, ServiceCountry:$c.Country}')
  RID=$(rest POST /sobjects/QuoteLineItemRecipient "$RB" | jq -r '.id // empty' 2>/dev/null); echo "RECIPIENT $N $RID $C"
  for LI in $(q "SELECT Id FROM QuoteLineItem WHERE QuoteId='$QUOTE' AND QuoteLineGroup.Location_Account__c='$LA'" | jq -r '.[].Id'); do
    OUT=$(rest PATCH /sobjects/QuoteLineItem/$LI "{\"QuoteLineItemRecipientId\":\"$RID\"}" | tr -d '\n' | head -c 300); [ -n "$OUT" ] && echo "LINK $OUT"
  done
done
echo "REPRICE $(rest POST /connect/rev/sales-transaction/actions/place "{\"pricingPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"graph\":{\"graphId\":\"tx\",\"records\":[{\"referenceId\":\"q1\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$QUOTE\"}}}]}}" | tr -d '\n' | head -c 400)"
sleep 8
echo "TAX AFTER $(q "SELECT QuoteLineGroup.Name, Product2.ProductCode, TotalTaxAmount, QuoteLineItemRecipient.ServiceState FROM QuoteLineItem WHERE QuoteId='$QUOTE' AND Product2.ProductCode IN ('MB-ACC','MB-DCV')") QUOTE $(q "SELECT TotalTaxAmount, CalculationStatus FROM Quote WHERE Id='$QUOTE'")"
echo "TAXLINES $(q "SELECT QuoteLineItem.Product2.ProductCode, Amount, Rate FROM QuoteLineItemTaxLineItem WHERE QuoteLineItem.QuoteId='$QUOTE' AND Amount > 0" 2>/dev/null)"
echo "IDS quote=$QUOTE opp=$OPP"
