#!/usr/bin/env bash
# CREATES test data "FX Test": sets the GBP Ultimate (Term Monthly) local entry to 0 for the test and RESTORES it at the end.
# GBP quote: list price = USD List Price x Exchange Rate; rate change -> new price; EUR quote with a local price keeps it.
set -uo pipefail
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
rest() { sf api request rest "$API$2" --method "$1" ${3:+--body "$3"} --target-org target 2>&1; }
ACC=$(q "SELECT Id FROM Account WHERE Name = 'Pulse Fitness Brands' LIMIT 1" | jq -r '.[0].Id // empty'); [ -z "$ACC" ] && ACC=$(q "SELECT AccountId FROM Quote WHERE CalculationStatus = 'CompletedWithPricing' ORDER BY LastModifiedDate DESC LIMIT 1" | jq -r '.[0].AccountId')
CON=$(q "SELECT Id FROM Contact WHERE AccountId = '$ACC' LIMIT 1" | jq -r '.[0].Id // empty')
[ -z "$CON" ] && CON=$(sf data create record -s Contact -v "LastName='FX Tester' AccountId=$ACC" --target-org target --json | jq -r .result.id)
TODAY=$(date -u +%Y-%m-%d); END=$(date -u -d '+12 months -1 day' +%Y-%m-%d)
quote() { local CUR=$1 PB=$2; OPP=$(sf data create record -s Opportunity -v "Name='FX Test $CUR' AccountId=$ACC StageName=Prospecting CloseDate=$TODAY Pricebook2Id=$PB CurrencyIsoCode=$CUR" --target-org target --json | jq -r '.result.id // .message')
  sf data create record -s Quote -v "Name='FX Test $CUR' OpportunityId=$OPP Pricebook2Id=$PB BillToContactId=$CON StartDate=$TODAY RLM_TermMonths__c=12" --target-org target --json | jq -r '.result.id // .message'; }
addline() { local QU=$1 E=$2 P=$3; B=$(jq -nc --arg id "$QU" --arg p "$P" --arg e "$E" --arg s "$TODAY" --arg en "$END" '{pricingPref: "Force", catalogRatesPref: "Skip", configurationPref: {configurationMethod: "Skip"}, taxPref: "Skip",
    graph: {graphId: "fx", records: [{referenceId: "q1", record: {attributes: {type: "Quote", method: "PATCH", id: $id}, Description: "FX test"}},
      {referenceId: "l1", record: {attributes: {type: "QuoteLineItem", method: "POST"}, QuoteId: "@{q1.id}", Product2Id: $p, PricebookEntryId: $e, Quantity: 1, StartDate: $s, EndDate: $en, PeriodBoundary: "Anniversary", BillingFrequency: "Monthly"}}]}}')
  echo "  add line: $(rest POST /connect/rev/sales-transaction/actions/place "$B" | jq -c "{isSuccess, e: .errorResponse[0].message}")" >&2; sleep 8
  q "SELECT Quote.QuoteNumber, Quote.MB_FX_Rate__c, UnitPrice, NetUnitPrice FROM QuoteLineItem WHERE QuoteId = '$QU' ORDER BY CreatedDate DESC LIMIT 1" | jq -c '.[0] | {quote: .Quote.QuoteNumber, rate: .Quote.MB_FX_Rate__c, listPrice: .UnitPrice, net: .NetUnitPrice}'; }
refresh() { for t in Price_Book_Entry_Decision_Table_v2 MB_PBE_FX; do
    B0=$(q "SELECT LastSyncDate FROM DecisionTable WHERE DeveloperName = '$t'" | jq -r '.[0].LastSyncDate')
    rest POST /actions/standard/refreshDecisionTable "{\"inputs\":[{\"DecisionTableApiName\":\"$t\"}]}" >/dev/null
    for i in $(seq 1 15); do sleep 15; L=$(q "SELECT LastSyncDate FROM DecisionTable WHERE DeveloperName = '$t'" | jq -r '.[0].LastSyncDate'); [ "$L" != "$B0" ] && break; done; echo "  refreshed $t ($L)" >&2; done
  rest GET /connect/core-pricing/sync/syncData >/dev/null; sleep 10; }
cmp() { python3 -c "import sys;a,b=float('$1'),float('$2');print('PASS' if abs(a-b)<0.011 else 'FAIL')"; }
for CUR in GBP EUR; do
  E=$(q "SELECT Id, UnitPrice, MB_USD_List_Price__c, Product2Id, Pricebook2Id, Pricebook2.Name FROM PricebookEntry WHERE CurrencyIsoCode = '$CUR' AND IsActive = true AND Product2.ProductCode = 'MB-ULT' AND ProductSellingModel.Name = 'Term Monthly' AND Pricebook2.MB_FX_Source_Pricebook__c != null LIMIT 1" | jq -c '.[0]')
  echo "== $CUR entry $(echo "$E" | jq -c '{book: .Pricebook2.Name, local: .UnitPrice, usd: .MB_USD_List_Price__c}')"
  EID=$(echo "$E" | jq -r .Id); OLD=$(echo "$E" | jq -r .UnitPrice); USDP=$(echo "$E" | jq -r .MB_USD_List_Price__c)
  [ "$CUR" = GBP ] && sf data update record -s PricebookEntry -i $EID -v "UnitPrice=0" --target-org target --json | jq -c '{zeroed: .status}' && refresh
  QU=$(quote $CUR $(echo "$E" | jq -r .Pricebook2Id)); RATE=$(q "SELECT MB_FX_Rate__c FROM Quote WHERE Id = '$QU'" | jq -r '.[0].MB_FX_Rate__c'); echo "  quote rate $RATE"
  L=$(addline $QU $EID $(echo "$E" | jq -r .Product2Id)); echo "  $L"; LP=$(echo "$L" | jq -r .listPrice)
  if [ "$CUR" = GBP ]; then EXP=$(python3 -c "print(round($USDP*$RATE,2))"); echo "  $(cmp $LP $EXP) local 0 -> USD $USDP x $RATE = $EXP (got $LP)"
    sf data update record -s Quote -i $QU -v "MB_FX_Rate__c=0.8" --target-org target --json >/dev/null
    L2=$(addline $QU $EID $(echo "$E" | jq -r .Product2Id)); LP2=$(echo "$L2" | jq -r .listPrice); EXP2=$(python3 -c "print(round($USDP*0.8,2))"); echo "  $(cmp $LP2 $EXP2) rate changed to 0.8 -> $EXP2 (got $LP2)"
    sf data update record -s PricebookEntry -i $EID -v "UnitPrice=$OLD" --target-org target --json | jq -c "{restored_local_price: .status, value: $OLD}"; refresh
  else echo "  $(cmp $LP $OLD) local price $OLD kept (got $LP)"; fi
done
