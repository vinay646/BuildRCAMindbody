#!/usr/bin/env bash
# CHANGES QA (new test opportunity + quote, Groups Test Corp): 2 location groups -> sync -> approve/present -> Closed Won -> expect 2 orders
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1; }
upd() { sf data update record --sobject $1 --record-id $2 --values "$3" --target-org target --json | jq -c '{status, message: (.message // "" | .[0:500])}'; }
R=001i800000DPZcbAAH; L1=001i800000DPUcxAAH; L2=001i800000DObOlAAL
PB=$(q "SELECT Id FROM Pricebook2 WHERE Name='North America & Asia (USD)'" | jq -r '.[0].Id')
CON=$(q "SELECT Id FROM Contact WHERE AccountId='$R' AND Billing_contact__c = true LIMIT 1" | jq -r '.[0].Id // empty')
OPP=$(sf data create record --sobject Opportunity --values "Name='Location Won Test' AccountId=$R StageName=Prospecting CloseDate=$(date -u +%Y-%m-%d) Pricebook2Id=$PB CurrencyIsoCode=USD" --target-org target --json | jq -r '.result.id // .message')
QUOTE=$(rest POST /sobjects/Quote "{\"Name\":\"Location Won Test\",\"OpportunityId\":\"$OPP\",\"Pricebook2Id\":\"$PB\",\"BillToContactId\":\"$CON\",\"RLM_TermMonths__c\":12,\"StartDate\":\"$(date -u +%Y-%m-%d)\",\"Location_count__c\":2}" | jq -r '.id // empty' 2>/dev/null); echo "QUOTE $QUOTE OPP $OPP"
[ -z "$QUOTE" ] && exit 0
for G in "1:$L1:Groups Test Downtown 12120545" "2:$L2:Groups Test Uptown 12120545"; do IFS=: read SO LA NM <<< "$G"
  S=$(q "SELECT Id FROM ContactPointAddress WHERE ParentId='$LA' AND AddressType IN ('Shipping','Both') LIMIT 1" | jq -r '.[0].Id // empty')
  rest POST /sobjects/QuoteLineGroup "{\"QuoteId\":\"$QUOTE\",\"Name\":\"$NM\",\"SortOrder\":$SO,\"Location_Account__c\":\"$LA\",\"Ship_To_Address__c\":\"$S\"}" >/dev/null
done
sed -e "s/QUOTE_ID/$QUOTE/" -e "s/PLANS/'$L1:MB-ACC'/" scripts/usage/apex/qlg_plans_run.apex > /tmp/run.apex; ./scripts/run-apex.sh /tmp/run.apex "plans"
G2=$(q "SELECT Id FROM QuoteLineGroup WHERE QuoteId='$QUOTE' AND SortOrder=2" | jq -r '.[0].Id')
DCV=$(q "SELECT Id, Product2Id FROM PricebookEntry WHERE Product2.ProductCode='MB-DCV' AND Pricebook2Id='$PB' AND CurrencyIsoCode='USD' AND IsActive=true LIMIT 1" | jq -c '.[0]')
BD=$(jq -nc --arg q "$QUOTE" --arg g "$G2" --argjson p "$DCV" '{pricingPref:"Force", taxPref:"Skip", configurationPref:{configurationMethod:"System", configurationOptions:{addDefaultConfiguration:true, executeConfigurationRules:true, validateProductCatalog:true, validateAmendRenewCancel:true}}, graph:{graphId:"dcv", records:[{referenceId:"q1", record:{attributes:{type:"Quote", method:"PATCH", id:$q}}},{referenceId:"l1", record:{attributes:{type:"QuoteLineItem", method:"POST"}, QuoteId:$q, QuoteLineGroupId:$g, Product2Id:$p.Product2Id, PricebookEntryId:$p.Id, Quantity:1, StartDate:(now|strftime("%Y-%m-%d"))}}]}}')
rest POST /connect/rev/sales-transaction/actions/place "$BD" >/dev/null
echo "RTEL $(q "SELECT COUNT(Id) n FROM RevenueTransactionErrorLog WHERE PrimaryRecordId='$QUOTE'")"
echo "SYNC $(upd Opportunity $OPP "SyncedQuoteId=$QUOTE")"
echo "QUOTE APPROVAL FIELDS $(sf sobject describe --sobject Quote --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Approv";"i")) | .name]')"
echo "Q STATUS VALUES $(sf sobject describe --sobject Quote --target-org target --json | jq -c '[.result.fields[] | select(.name=="Status") | .picklistValues[].value]')"
for v in "RLM_Approval_Status__c=Approved" "Status=Approved" "Status=Presented"; do echo "QSET $v $(upd Quote $QUOTE "$v")"; done
sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"graph\":{\"graphId\":\"rp\",\"records\":[{\"referenceId\":\"q1\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$QUOTE\"}}}]}}" --target-org target >/dev/null 2>&1
sleep 8
echo "Q $(q "SELECT Status, StartDate, CalculationStatus FROM Quote WHERE Id='$QUOTE'")"
echo "WON $(sf api request rest "$API/sobjects/Opportunity/$OPP" --method PATCH --body '{"StageName":"Closed Won","Win_Reason__c":"Product/Service Fit"}' --target-org target 2>&1 | tr -d '\n' | head -c 800)"
sleep 150
echo "OPP $(q "SELECT StageName, Created_Order__r.OrderNumber, Order_Creation_Status__c, Order_Creation_Error__c FROM Opportunity WHERE Id='$OPP'")"
echo "ORDERS $(q "SELECT OrderNumber, Status, Account.Name, Billing_Account__r.Name, BillToContact.Name, ShippingStreet, EffectiveDate, (SELECT Name FROM OrderItemGroups) FROM Order WHERE QuoteId='$QUOTE' ORDER BY OrderNumber")"
echo "IDS quote=$QUOTE opp=$OPP"
