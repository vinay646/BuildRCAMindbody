#!/usr/bin/env bash
# CHANGES QA (new test quote, Groups Test Corp): build quote with 2 location plans, then createOrdersFromQuote CreateOrderByGroup; inspect orders
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1; }
echo "RTEL OLD $(q "SELECT Id, Name, PrimaryRecordId, ErrorMessage, CreatedDate FROM RevenueTransactionErrorLog WHERE PrimaryRecordId IN ('0Q0i8000000CNQfCAO','0Q0i8000000CNGzCAO') LIMIT 5" | head -c 1500)"
R=001i800000DPZcbAAH; L1=001i800000DPUcxAAH; L2=001i800000DObOlAAL
PB=$(q "SELECT Id FROM Pricebook2 WHERE Name='North America & Asia (USD)'" | jq -r '.[0].Id')
CON=$(q "SELECT Id FROM Contact WHERE AccountId='$R' AND Billing_contact__c = true LIMIT 1" | jq -r '.[0].Id // empty')
OPP=$(sf data create record --sobject Opportunity --values "Name='Orders By Group Test' AccountId=$R StageName=Prospecting CloseDate=$(date -u +%Y-%m-%d) Pricebook2Id=$PB CurrencyIsoCode=USD" --target-org target --json | jq -r '.result.id // .message')
QUOTE=$(rest POST /sobjects/Quote "{\"Name\":\"Orders By Group Test\",\"OpportunityId\":\"$OPP\",\"Pricebook2Id\":\"$PB\",\"BillToContactId\":\"$CON\",\"RLM_TermMonths__c\":12,\"Location_count__c\":2}" | jq -r '.id // empty' 2>/dev/null); echo "QUOTE $QUOTE OPP $OPP"
[ -z "$QUOTE" ] && exit 0
for G in "1:$L1:Groups Test Downtown 12120545" "2:$L2:Groups Test Uptown 12120545"; do IFS=: read SO LA NM <<< "$G"
  S=$(q "SELECT Id FROM ContactPointAddress WHERE ParentId='$LA' AND AddressType IN ('Shipping','Both') LIMIT 1" | jq -r '.[0].Id // empty')
  rest POST /sobjects/QuoteLineGroup "{\"QuoteId\":\"$QUOTE\",\"Name\":\"$NM\",\"SortOrder\":$SO,\"Location_Account__c\":\"$LA\",\"Ship_To_Address__c\":\"$S\"}" >/dev/null
done
sed -e "s/QUOTE_ID/$QUOTE/" -e "s/PLANS/'$L1:MB-ACC', '$L2:MB-STR'/" scripts/usage/apex/qlg_plans_run.apex > /tmp/run.apex; ./scripts/run-apex.sh /tmp/run.apex "plans"
echo "RTEL NEW $(q "SELECT COUNT(Id) n FROM RevenueTransactionErrorLog WHERE PrimaryRecordId='$QUOTE'")"
echo "CALL $(rest POST /actions/standard/createOrdersFromQuote "{\"inputs\":[{\"quoteId\":\"$QUOTE\",\"orderCreationMethod\":\"CreateOrderByGroup\"}]}" | tr -d '\n' | head -c 800)"
OF=$(sf sobject describe --sobject Order --target-org target --json | jq -r '[.result.fields[] | select(.type!="address" and .type!="location") | .name] | join(",")')
show() { echo "ORDERS_$1 $(sf data query --query "SELECT $OF FROM Order WHERE QuoteId='$QUOTE'" --target-org target --json | jq -c '[.result.records[] | del(.attributes) | with_entries(select(.value != null and .value != false and .value != 0))]' | head -c 3500)"; }
sleep 2; show NOW
sleep 90; show LATER
echo "OIG $(q "SELECT Order.OrderNumber, Name, SortOrder, Location_Account__r.Name, CreatedDate FROM OrderItemGroup WHERE Order.QuoteId='$QUOTE'")"
echo "OI $(q "SELECT Order.OrderNumber, Product2.ProductCode, OrderItemGroup.Name, Location_Account__r.Name, CreatedDate FROM OrderItem WHERE Order.QuoteId='$QUOTE' AND Product2.ProductCode IN ('MB-STR','MB-ACC')")"
echo "IDS quote=$QUOTE opp=$OPP"
