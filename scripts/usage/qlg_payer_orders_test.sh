#!/usr/bin/env bash
# CHANGES QA: deploy QLG Resolved Payer field + flows MB_QLG_Resolved_Payer, MB_Order_Location_Payer; then test on a new quote (Groups Test Corp):
# groups get payer -> orders by group -> each order gets location account + billing account -> activate -> billing/asset check
B=deploy/qlg/main/default
res() { jq -c '{status: .result.status, err: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | "\(.fullName): \(.problem)"]}' 2>/dev/null; }
echo "DEPLOY FIELD+PERMSET $(sf project deploy start --metadata "CustomField:QuoteLineGroup.Resolved_Payer__c" --metadata "PermissionSet:MB_Location_Groups" --source-dir $B/objects/QuoteLineGroup/fields/Resolved_Payer__c.field-meta.xml --source-dir $B/permissionsets --target-org target --wait 30 --json 2>&1 | res)"
echo "DEPLOY FLOWS $(sf project deploy start --source-dir $B/flows/MB_QLG_Resolved_Payer.flow-meta.xml --source-dir $B/flows/MB_Order_Location_Payer.flow-meta.xml --target-org target --wait 30 --json 2>&1 | res)"
echo "ORDER BILLING_ACCOUNT TYPE $(sf sobject describe --sobject Order --target-org target --json | jq -c '[.result.fields[] | select(.name=="Billing_Account__c") | {t:.type, r:.referenceTo}]')"
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1; }
R=001i800000DPZcbAAH; L1=001i800000DPUcxAAH; L2=001i800000DObOlAAL
PB=$(q "SELECT Id FROM Pricebook2 WHERE Name='North America & Asia (USD)'" | jq -r '.[0].Id')
CON=$(q "SELECT Id FROM Contact WHERE AccountId='$R' AND Billing_contact__c = true LIMIT 1" | jq -r '.[0].Id // empty')
OPP=$(sf data create record --sobject Opportunity --values "Name='Location Orders Test' AccountId=$R StageName=Prospecting CloseDate=$(date -u +%Y-%m-%d) Pricebook2Id=$PB CurrencyIsoCode=USD" --target-org target --json | jq -r '.result.id // .message')
QUOTE=$(rest POST /sobjects/Quote "{\"Name\":\"Location Orders Test\",\"OpportunityId\":\"$OPP\",\"Pricebook2Id\":\"$PB\",\"BillToContactId\":\"$CON\",\"RLM_TermMonths__c\":12,\"Location_count__c\":2}" | jq -r '.id // empty' 2>/dev/null); echo "QUOTE $QUOTE OPP $OPP"
[ -z "$QUOTE" ] && exit 0
for G in "1:$L1:Groups Test Downtown 12120545" "2:$L2:Groups Test Uptown 12120545"; do IFS=: read SO LA NM <<< "$G"
  S=$(q "SELECT Id FROM ContactPointAddress WHERE ParentId='$LA' AND AddressType IN ('Shipping','Both') LIMIT 1" | jq -r '.[0].Id // empty')
  rest POST /sobjects/QuoteLineGroup "{\"QuoteId\":\"$QUOTE\",\"Name\":\"$NM\",\"SortOrder\":$SO,\"Location_Account__c\":\"$LA\",\"Ship_To_Address__c\":\"$S\"}" >/dev/null
done
echo "GROUP PAYERS $(q "SELECT Name, Location_Account__r.Name, Resolved_Payer__r.Name FROM QuoteLineGroup WHERE QuoteId='$QUOTE' ORDER BY SortOrder")"
sed -e "s/QUOTE_ID/$QUOTE/" -e "s/PLANS/'$L1:MB-ACC'/" scripts/usage/apex/qlg_plans_run.apex > /tmp/run.apex; ./scripts/run-apex.sh /tmp/run.apex "plans"
G2=$(q "SELECT Id FROM QuoteLineGroup WHERE QuoteId='$QUOTE' AND SortOrder=2" | jq -r '.[0].Id')
DCV=$(q "SELECT Id, Product2Id FROM PricebookEntry WHERE Product2.ProductCode='MB-DCV' AND Pricebook2Id='$PB' AND CurrencyIsoCode='USD' AND IsActive=true LIMIT 1" | jq -c '.[0]')
BD=$(jq -nc --arg q "$QUOTE" --arg g "$G2" --argjson p "$DCV" '{pricingPref:"Force", taxPref:"Skip", configurationPref:{configurationMethod:"System", configurationOptions:{addDefaultConfiguration:true, executeConfigurationRules:true, validateProductCatalog:true, validateAmendRenewCancel:true}}, graph:{graphId:"dcv", records:[{referenceId:"q1", record:{attributes:{type:"Quote", method:"PATCH", id:$q}}},{referenceId:"l1", record:{attributes:{type:"QuoteLineItem", method:"POST"}, QuoteId:$q, QuoteLineGroupId:$g, Product2Id:$p.Product2Id, PricebookEntryId:$p.Id, Quantity:1, StartDate:(now|strftime("%Y-%m-%d"))}}]}}')
rest POST /connect/rev/sales-transaction/actions/place "$BD" >/dev/null
echo "RTEL $(q "SELECT COUNT(Id) n FROM RevenueTransactionErrorLog WHERE PrimaryRecordId='$QUOTE'")"
echo "CALL $(rest POST /actions/standard/createOrdersFromQuote "{\"inputs\":[{\"quoteId\":\"$QUOTE\",\"orderCreationMethod\":\"CreateOrderByGroup\"}]}" | jq -c '.[0] | {isSuccess, errors, out: .outputValues.orderIds}')"
sleep 40
ORD() { q "SELECT OrderNumber, Status, Account.Name, Billing_Account__r.Name, BillToContact.Name, BillingStreet, BillingCity, ShippingStreet, ShippingCity, (SELECT Name FROM OrderItemGroups) FROM Order WHERE QuoteId='$QUOTE' ORDER BY OrderNumber"; }
echo "ORDERS $(ORD)"
for O in $(q "SELECT Id FROM Order WHERE QuoteId='$QUOTE'" | jq -r '.[].Id'); do
  echo "ACTIVATE $O $(sf data update record --sobject Order --record-id $O --values "Status=Activated" --target-org target --json | jq -c '{status, message, data: (.data // null)}' | head -c 700)"
done
sleep 150
echo "ORDERS AFTER $(q "SELECT OrderNumber, Status, Account.Name, Billing_Account__r.Name FROM Order WHERE QuoteId='$QUOTE' ORDER BY OrderNumber")"
echo "ASSETS $(q "SELECT Name, Account.Name, Location_Account__r.Name, Street FROM Asset WHERE Id IN (SELECT AssetId FROM AssetActionSource WHERE ReferenceEntityItem.Order.QuoteId='$QUOTE')" 2>/dev/null)"
echo "ASSETS2 $(q "SELECT Name, Account.Name, Location_Account__r.Name, Street FROM Asset WHERE AccountId IN ('$L1','$L2') AND CreatedDate = TODAY")"
echo "BS $(q "SELECT BillingScheduleNumber, Status, BillingAccount.Name, BillingScheduleGroup.BillingAccount.Name, BillingScheduleGroup.BillingArrangement.Name, Location_Account__r.Name FROM BillingSchedule WHERE ReferenceEntity.Name LIKE '%' AND ReferenceEntityId IN (SELECT Id FROM Order WHERE QuoteId='$QUOTE')" 2>/dev/null)"
echo "IDS quote=$QUOTE opp=$OPP"
