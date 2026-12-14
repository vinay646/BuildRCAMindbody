#!/usr/bin/env bash
# CHANGES QA (new test quote, Groups Test Corp): Downtown = Accelerate, Uptown = Data conversion (one plan only, so the old one-plan rule passes);
# createOrdersFromQuote CreateOrderByGroup; inspect how each order maps to its group. Also lists payer fields (read only).
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1; }
echo "QUOTE PAYER FIELDS $(sf sobject describe --sobject Quote --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Payer|Bill";"i")) | {n:.name,t:.type,r:.referenceTo}]')"
echo "ACCOUNT PAYER $(q "SELECT Name, Payer__c, Resolved_Payer_Id__c, Resolved_Payer_Name__c FROM Account WHERE Id IN ('001i800000DPUcxAAH','001i800000DObOlAAL','001i800000DPZcbAAH')")"
echo "ACCOUNT PAYER FIELD TYPES $(sf sobject describe --sobject Account --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Resolved|Payer__c";"i")) | {n:.name,t:.type,calc:.calculated,f:(.calculatedFormula // "" | .[0:200])}]')"
R=001i800000DPZcbAAH; L1=001i800000DPUcxAAH; L2=001i800000DObOlAAL
PB=$(q "SELECT Id FROM Pricebook2 WHERE Name='North America & Asia (USD)'" | jq -r '.[0].Id')
CON=$(q "SELECT Id FROM Contact WHERE AccountId='$R' AND Billing_contact__c = true LIMIT 1" | jq -r '.[0].Id // empty')
OPP=$(sf data create record --sobject Opportunity --values "Name='Orders By Group Test 2' AccountId=$R StageName=Prospecting CloseDate=$(date -u +%Y-%m-%d) Pricebook2Id=$PB CurrencyIsoCode=USD" --target-org target --json | jq -r '.result.id // .message')
QUOTE=$(rest POST /sobjects/Quote "{\"Name\":\"Orders By Group Test 2\",\"OpportunityId\":\"$OPP\",\"Pricebook2Id\":\"$PB\",\"BillToContactId\":\"$CON\",\"RLM_TermMonths__c\":12,\"Location_count__c\":2}" | jq -r '.id // empty' 2>/dev/null); echo "QUOTE $QUOTE OPP $OPP"
[ -z "$QUOTE" ] && exit 0
for G in "1:$L1:Groups Test Downtown 12120545" "2:$L2:Groups Test Uptown 12120545"; do IFS=: read SO LA NM <<< "$G"
  S=$(q "SELECT Id FROM ContactPointAddress WHERE ParentId='$LA' AND AddressType IN ('Shipping','Both') LIMIT 1" | jq -r '.[0].Id // empty')
  rest POST /sobjects/QuoteLineGroup "{\"QuoteId\":\"$QUOTE\",\"Name\":\"$NM\",\"SortOrder\":$SO,\"Location_Account__c\":\"$LA\",\"Ship_To_Address__c\":\"$S\"}" >/dev/null
done
sed -e "s/QUOTE_ID/$QUOTE/" -e "s/PLANS/'$L1:MB-ACC'/" scripts/usage/apex/qlg_plans_run.apex > /tmp/run.apex; ./scripts/run-apex.sh /tmp/run.apex "plans"
G2=$(q "SELECT Id FROM QuoteLineGroup WHERE QuoteId='$QUOTE' AND SortOrder=2" | jq -r '.[0].Id')
DCV=$(q "SELECT Id, Product2Id FROM PricebookEntry WHERE Product2.ProductCode='MB-DCV' AND Pricebook2Id='$PB' AND CurrencyIsoCode='USD' AND IsActive=true LIMIT 1" | jq -c '.[0]')
B=$(jq -nc --arg q "$QUOTE" --arg g "$G2" --argjson p "$DCV" '{pricingPref:"Force", taxPref:"Skip", configurationPref:{configurationMethod:"System", configurationOptions:{addDefaultConfiguration:true, executeConfigurationRules:true, validateProductCatalog:true, validateAmendRenewCancel:true}}, graph:{graphId:"dcv", records:[{referenceId:"q1", record:{attributes:{type:"Quote", method:"PATCH", id:$q}}},{referenceId:"l1", record:{attributes:{type:"QuoteLineItem", method:"POST"}, QuoteId:$q, QuoteLineGroupId:$g, Product2Id:$p.Product2Id, PricebookEntryId:$p.Id, Quantity:1, StartDate:(now|strftime("%Y-%m-%d"))}}]}}')
echo "DCV $(rest POST /connect/rev/sales-transaction/actions/place "$B" | tr -d '\n' | head -c 400)"
echo "RTEL $(q "SELECT COUNT(Id) n FROM RevenueTransactionErrorLog WHERE PrimaryRecordId='$QUOTE'")"
echo "LINES $(q "SELECT QuoteLineGroup.Name, Product2.ProductCode FROM QuoteLineItem WHERE QuoteId='$QUOTE' AND Product2.ProductCode IN ('MB-ACC','MB-DCV')")"
echo "CALL $(rest POST /actions/standard/createOrdersFromQuote "{\"inputs\":[{\"quoteId\":\"$QUOTE\",\"orderCreationMethod\":\"CreateOrderByGroup\"}]}" | tr -d '\n' | head -c 600)"
OF=$(sf sobject describe --sobject Order --target-org target --json | jq -r '[.result.fields[] | select(.type!="address" and .type!="location") | .name] | join(",")')
show() { echo "ORDERS_$1 $(sf data query --query "SELECT $OF FROM Order WHERE QuoteId='$QUOTE'" --target-org target --json | jq -c '[.result.records[] | del(.attributes) | with_entries(select(.value != null and .value != false and .value != 0))]' | head -c 3000)"; }
sleep 2; show NOW
sleep 100; show LATER
echo "OIG $(q "SELECT Order.OrderNumber, Name, SortOrder, Location_Account__r.Name, CreatedDate FROM OrderItemGroup WHERE Order.QuoteId='$QUOTE'")"
echo "OI $(q "SELECT Order.OrderNumber, Product2.ProductCode, OrderItemGroup.Name, Location_Account__r.Name, CreatedDate FROM OrderItem WHERE Order.QuoteId='$QUOTE' AND Product2.ProductCode IN ('MB-ACC','MB-DCV')")"
echo "IDS quote=$QUOTE opp=$OPP"
