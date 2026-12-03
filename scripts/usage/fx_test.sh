#!/usr/bin/env bash
# CREATES test data: "FX Test" GBP and EUR quotes with one Ultimate line; checks List Price = USD list price x quote Exchange Rate, then a manual rate change
set -uo pipefail
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1; }
ACC=$(q "SELECT Id FROM Account WHERE Name = 'Pulse Fitness Brands' LIMIT 1" | jq -r '.[0].Id')
CON=$(q "SELECT Id FROM Contact WHERE AccountId = '$ACC' LIMIT 1" | jq -r '.[0].Id')
USDPB=$(q "SELECT Id FROM Pricebook2 WHERE Name = 'North America & Asia (USD)'" | jq -r '.[0].Id')
USDP=$(q "SELECT UnitPrice, ProductSellingModelId FROM PricebookEntry WHERE Product2.ProductCode = 'MB-ULT' AND Pricebook2Id = '$USDPB' AND IsActive = true AND ProductSellingModel.Name = 'Term Monthly' LIMIT 1")
echo "USD list price MB-ULT Term Monthly: $USDP"; PSM=$(echo "$USDP" | jq -r '.[0].ProductSellingModelId'); UP=$(echo "$USDP" | jq -r '.[0].UnitPrice')
TODAY=$(date -u +%Y-%m-%d); END=$(date -u -d '+12 months -1 day' +%Y-%m-%d)
for CUR in GBP EUR; do
  PB=$(q "SELECT Pricebook2Id FROM PricebookEntry WHERE CurrencyIsoCode = '$CUR' AND IsActive = true AND Pricebook2.IsStandard = false AND Pricebook2.Name != 'Mindbody Floor Prices' AND Product2.ProductCode = 'MB-ULT' LIMIT 1" | jq -r '.[0].Pricebook2Id')
  PBE=$(q "SELECT Id, Product2Id, UnitPrice FROM PricebookEntry WHERE Product2.ProductCode = 'MB-ULT' AND Pricebook2Id = '$PB' AND CurrencyIsoCode = '$CUR' AND ProductSellingModelId = '$PSM' LIMIT 1")
  PBEID=$(echo "$PBE" | jq -r '.[0].Id'); PROD=$(echo "$PBE" | jq -r '.[0].Product2Id'); echo "== $CUR price book $PB, local entry price $(echo "$PBE" | jq -r '.[0].UnitPrice')"
  OPP=$(sf data create record -s Opportunity -v "Name='FX Test $CUR' AccountId=$ACC StageName=Prospecting CloseDate=$TODAY Pricebook2Id=$PB CurrencyIsoCode=$CUR" --target-org target --json | jq -r '.result.id // .message')
  QUOTE=$(sf data create record -s Quote -v "Name='FX Test $CUR' OpportunityId=$OPP Pricebook2Id=$PB BillToContactId=$CON StartDate=$TODAY RLM_TermMonths__c=12" --target-org target --json | jq -r '.result.id // .message')
  ADD=$(jq -nc --arg id "$QUOTE" --arg p "$PROD" --arg e "$PBEID" --arg s "$TODAY" --arg en "$END" '{pricingPref: "Force", catalogRatesPref: "Skip", configurationPref: {configurationMethod: "Skip"}, taxPref: "Skip",
    graph: {graphId: "fxadd", records: [{referenceId: "q1", record: {attributes: {type: "Quote", method: "PATCH", id: $id}, Description: "FX add line"}},
      {referenceId: "l1", record: {attributes: {type: "QuoteLineItem", method: "POST"}, QuoteId: "@{q1.id}", Product2Id: $p, PricebookEntryId: $e, Quantity: 1, StartDate: $s, EndDate: $en, PeriodBoundary: "Anniversary", BillingFrequency: "Monthly"}}]}}')
  echo "  add line: $(rest POST /connect/rev/sales-transaction/actions/place "$ADD" | jq -c '{isSuccess, errorResponse}')"; sleep 8
  LID=$(q "SELECT Id FROM QuoteLineItem WHERE QuoteId = '$QUOTE' LIMIT 1" | jq -r '.[0].Id')
  place() { RB=$(jq -nc --arg id "$QUOTE" --arg lid "$LID" --argjson h "$1" '{pricingPref: "Force", catalogRatesPref: "Skip", configurationPref: {configurationMethod: "Skip"}, taxPref: "Skip",
    graph: {graphId: "fx", records: [{referenceId: "q1", record: ({attributes: {type: "Quote", method: "PATCH", id: $id}} + $h)}, {referenceId: "l1", record: {attributes: {type: "QuoteLineItem", method: "PATCH", id: $lid}, Quantity: 1}}]}}')
    rest POST /connect/rev/sales-transaction/actions/place "$RB" | jq -c '{isSuccess, errorResponse}'; sleep 8; }
  place '{"Description": "FX reprice"}'
  R=$(q "SELECT Quote.QuoteNumber, Quote.CurrencyIsoCode, Quote.MB_FX_Rate__c, ListPrice, UnitPrice, NetUnitPrice, TotalPrice FROM QuoteLineItem WHERE Id = '$LID'"); echo "  RESULT $R"
  RATE=$(echo "$R" | jq -r '.[0].Quote.MB_FX_Rate__c'); LP=$(echo "$R" | jq -r '.[0].ListPrice')
  EXP=$(python3 -c "print(round($UP*$RATE,2))"); [ "$(python3 -c "print(abs($LP-$EXP)<0.011)")" = True ] && echo "  PASS list price $LP = $UP x $RATE" || echo "  FAIL list price $LP expected $EXP"
  place '{"MB_FX_Rate__c": 1.000000}'
  LP2=$(q "SELECT ListPrice FROM QuoteLineItem WHERE Id = '$LID'" | jq -r '.[0].ListPrice'); [ "$(python3 -c "print(abs($LP2-$UP)<0.011)")" = True ] && echo "  PASS manual rate 1.0 -> list price $LP2" || echo "  FAIL manual rate 1.0 -> list price $LP2 expected $UP"
done
