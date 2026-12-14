#!/usr/bin/env bash
# CHANGES QA (test quote 00000843 only): add Starter into empty group "New Group 3" via PST with default configuration; check bundle children
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1; }
Q=$(q "SELECT Id, Pricebook2Id, CurrencyIsoCode, RLM_TermMonths__c, StartDate__c FROM Quote WHERE QuoteNumber='00000843'" 2>/dev/null); echo "QUOTE $Q"
QID=$(q "SELECT Id FROM Quote WHERE QuoteNumber='00000843'" | jq -r '.[0].Id'); PB=$(q "SELECT Pricebook2Id FROM Quote WHERE Id='$QID'" | jq -r '.[0].Pricebook2Id')
G=$(q "SELECT Id FROM QuoteLineGroup WHERE QuoteId='$QID' AND Name='New Group 3'" | jq -r '.[0].Id'); echo "GROUP $G"
rest PATCH /sobjects/Quote/$QID '{"RLM_TermMonths__c":12}' >/dev/null
PBE=$(q "SELECT Id, Product2Id FROM PricebookEntry WHERE Product2.ProductCode='MB-STR' AND Pricebook2Id='$PB' AND CurrencyIsoCode='USD' AND IsActive=true AND ProductSellingModel.Name='Term Monthly' LIMIT 1" | jq -c '.[0]'); echo "PBE $PBE"
echo "STR BUNDLE CHILDREN $(q "SELECT ChildProduct.ProductCode, IsDefaultComponent, IsComponentRequired, Quantity FROM ProductRelatedComponent WHERE ParentProduct.ProductCode='MB-STR'")"
for MODE in A B; do
  if [ $MODE = A ]; then CP='{"configurationMethod":"System","configurationOptions":{"addDefaultConfiguration":true,"executeConfigurationRules":true,"validateProductCatalog":true,"validateAmendRenewCancel":true}}'; else CP='{"configurationMethod":"Skip"}'; fi
  [ $MODE = B ] && break
  BODY=$(jq -nc --arg q "$QID" --arg g "$G" --argjson p "$PBE" --argjson cp "$CP" '{pricingPref:"Force", taxPref:"Skip", configurationPref:$cp, graph:{graphId:"spike", records:[{referenceId:"q1", record:{attributes:{type:"Quote", method:"PATCH", id:$q}}},{referenceId:"l1", record:{attributes:{type:"QuoteLineItem", method:"POST"}, QuoteId:$q, QuoteLineGroupId:$g, Product2Id:$p.Product2Id, PricebookEntryId:$p.Id, Quantity:1, PeriodBoundary:"Anniversary", BillingFrequency:"Monthly"}}]}}')
  echo "PST $MODE $(rest POST /connect/rev/sales-transaction/actions/place "$BODY" | tr -d '\n' | head -c 900)"
done
sleep 5
echo "LINES IN GROUP $(q "SELECT Product2.ProductCode, Product2.Name, NetUnitPrice, StartDate, EndDate, SubscriptionTerm, Location_Account__c FROM QuoteLineItem WHERE QuoteLineGroupId='$G'")"
echo "RELS $(q "SELECT MainItem.Product2.ProductCode, AssociatedQuoteLineItem.Product2.ProductCode FROM QuoteLineRelationship WHERE MainItem.QuoteLineGroupId='$G'" 2>/dev/null)"
