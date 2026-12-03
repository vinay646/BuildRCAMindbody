#!/usr/bin/env bash
# CHANGES the org: quote exchange-rate pricing (option 1: USD List Price on price book entries).
#  1 deploy fields, flows (quote rate from Dated Exchange Rates, PBE USD List Price fill + sync), permission set; assign it
#  2 FX Source Price Book on price books that have no USD entries (-> North America & Asia (USD)); blank on the others
#  3 fill USD List Price on existing non-USD entries; Exchange Rate on draft non-USD quotes without one
#  4 lookup table MB_PBE_FX (+ pricing recipe, refresh)  5 context: MbFxRate <- Quote, MbFxUsdPrice (transient)
#  6 pricing procedure steps (active version, in place) with automatic rollback if pricing fails
set -uo pipefail
R=$(pwd); API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
dj() { jq -c '{status: .result.status, errors: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(. != null) | "\(.fullName): \(.problem)"]}'; }
echo "== 1 deploy"; sf project deploy start --source-dir deploy/fx-quote --target-org target --wait 30 --json 2>&1 | dj
PS=$(q "SELECT Id FROM PermissionSet WHERE Name = 'MB_FX_Pricing'" | jq -r '.[0].Id'); n=0
for u in $(q "SELECT Id FROM User WHERE IsActive = true AND UserType = 'Standard' AND Id NOT IN (SELECT AssigneeId FROM PermissionSetAssignment WHERE PermissionSetId = '$PS')" | jq -r '.[].Id'); do
  sf data create record -s PermissionSetAssignment -v "AssigneeId=$u PermissionSetId=$PS" --target-org target --json | jq -e .result.id >/dev/null && n=$((n+1)); done; echo "permission set assigned to $n users"
echo "== 2 price book sources"
USD=$(q "SELECT Id FROM Pricebook2 WHERE Name = 'North America & Asia (USD)'" | jq -r '.[0].Id')
WITHUSD=$(q "SELECT Pricebook2Id FROM PricebookEntry WHERE CurrencyIsoCode = 'USD' AND IsActive = true GROUP BY Pricebook2Id" | jq -r '.[].Pricebook2Id')
for pb in $(q "SELECT Id FROM Pricebook2 WHERE IsActive = true" | jq -r '.[].Id'); do
  if echo "$WITHUSD" | grep -q "$pb"; then v="MB_FX_Source_Pricebook__c=''"; else v="MB_FX_Source_Pricebook__c=$USD"; fi
  sf data update record -s Pricebook2 -i $pb -v "$v" --target-org target --json >/dev/null; done
echo "$(q "SELECT Name, MB_FX_Source_Pricebook__r.Name FROM Pricebook2 WHERE IsActive = true" | jq -c '[.[] | "\(.Name) -> \(.MB_FX_Source_Pricebook__r.Name // "own USD entries")"]')"
echo "== 3 fill USD List Price"
python3 - "$USD" <<'P'
import json, subprocess, sys
def q(s): return json.loads(subprocess.run(["sf","data","query","-q",s,"--target-org","target","--json"],capture_output=True,text=True).stdout)["result"]["records"]
src = {b["Id"]: b["MB_FX_Source_Pricebook__c"] or b["Id"] for b in q("SELECT Id, MB_FX_Source_Pricebook__c FROM Pricebook2")}
usd = {(e["Pricebook2Id"], e["Product2Id"], e["ProductSellingModelId"]): e["UnitPrice"] for e in q("SELECT Pricebook2Id, Product2Id, ProductSellingModelId, UnitPrice FROM PricebookEntry WHERE CurrencyIsoCode = 'USD'")}
rows, miss = [], 0
for e in q("SELECT Id, Pricebook2Id, Product2Id, ProductSellingModelId, MB_USD_List_Price__c FROM PricebookEntry WHERE CurrencyIsoCode != 'USD'"):
    p = usd.get((src.get(e["Pricebook2Id"]), e["Product2Id"], e["ProductSellingModelId"]))
    if p is None: miss += 1; continue
    if e["MB_USD_List_Price__c"] != p: rows.append(f'{e["Id"]},{p}')
open("fill.csv", "w").write("Id,MB_USD_List_Price__c\n" + "\n".join(rows) + "\n")
print("entries to fill", len(rows), "without a USD source", miss)
P
[ "$(wc -l < fill.csv)" -gt 1 ] && sf data update bulk --sobject PricebookEntry --file fill.csv --wait 10 --target-org target --json 2>&1 | jq -c '{status, result: (.result | {numberRecordsProcessed, numberRecordsFailed}?), message}'
echo "filled now: $(q "SELECT CurrencyIsoCode c, COUNT(Id) n FROM PricebookEntry WHERE CurrencyIsoCode != 'USD' AND MB_USD_List_Price__c != null GROUP BY CurrencyIsoCode" | jq -c '[.[] | "\(.c) \(.n)"]')"
for c in $(q "SELECT IsoCode FROM CurrencyType WHERE IsActive = true AND IsCorporate = false" | jq -r '.[].IsoCode'); do
  rate=$(q "SELECT ConversionRate FROM DatedConversionRate WHERE IsoCode = '$c' AND StartDate <= TODAY AND NextStartDate > TODAY" | jq -r '.[0].ConversionRate // empty')
  [ -z "$rate" ] && rate=$(q "SELECT ConversionRate FROM CurrencyType WHERE IsoCode = '$c'" | jq -r '.[0].ConversionRate')
  ids=$(q "SELECT Id FROM Quote WHERE CurrencyIsoCode = '$c' AND MB_FX_Rate__c = null AND Status = 'Draft'" | jq -r '.[].Id')
  k=0; for id in $ids; do sf data update record -s Quote -i $id -v "MB_FX_Rate__c=$rate" --target-org target --json >/dev/null && k=$((k+1)); done; echo "draft $c quotes given rate $rate: $k"
done
echo "== 4 lookup table"
DT=$(q "SELECT Id FROM DecisionTable WHERE DeveloperName = 'MB_PBE_FX'" | jq -r '.[0].Id // empty')
[ -z "$DT" ] && { sf project deploy start --source-dir deploy/fx-dt2 --target-org target --wait 30 --json 2>&1 | dj; sleep 5; DT=$(q "SELECT Id FROM DecisionTable WHERE DeveloperName = 'MB_PBE_FX'" | jq -r '.[0].Id'); }
RC=$(q "SELECT Id FROM PricingRecipe WHERE IsActive = true" | jq -r '.[0].Id')
[ "$(q "SELECT Id FROM PricingRecipeTableMapping WHERE PricingRecipeId = '$RC' AND LookupTableId = '$DT'" | jq length)" = 0 ] && sf data create record -s PricingRecipeTableMapping -v "PricingRecipeId=$RC LookupTableId=$DT PricingComponentType=ListPrice" --target-org target --json | jq -c '{recipe: .status, message}'
sf api request rest "$API/actions/standard/refreshDecisionTable" --method POST --body '{"inputs":[{"DecisionTableApiName":"MB_PBE_FX"}]}' --target-org target | jq -c '.[0].outputValues'
for i in 1 2 3 4 5 6 7 8; do sleep 20; s=$(q "SELECT Status, LastSyncDate FROM DecisionTable WHERE Id = '$DT'"); echo "table $s"; echo "$s" | grep -q '"LastSyncDate":"2' && break; done
echo "== 5 context"; ./scripts/usage/fx_ctx.sh
echo "== 6 pricing steps"
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
pp() { rm -rf d; sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target --json >/dev/null 2>&1
  F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1); mkdir -p d/expressionSetDefinition
  FX_DT_ID=$DT python3 "$R/scripts/usage/py/$1" "$F" d/expressionSetDefinition/RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml || return 1
  VID=$(sf data query -q "SELECT Id FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' AND IsActive = true" --target-org target --json | jq -r '.result.records[0].Id')
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=false' --target-org target --json >/dev/null
  sf project deploy start --source-dir d --target-org target --wait 30 --json 2>&1 | tee pd.json | dj
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=true' --target-org target --json | jq -c '{activate: .status, message}'
  sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1; sleep 15; grep -q '"status": *"Succeeded"' pd.json; }
try() { sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"catalogRatesPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"d\",\"records\":[{\"referenceId\":\"q\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$1\"},\"Description\":\"fx check\"}}]}}" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'; }
QT=$(q "SELECT Id FROM Quote WHERE CalculationStatus IN ('CompletedWithPricing','CompletedWithTax') AND Status = 'Draft' ORDER BY LastModifiedDate DESC LIMIT 1" | jq -r '.[0].Id')
if pp fx_pp_patch2.py; then r=$(try $QT); echo "CHECK pricing on $QT: $r"
  if echo "$r" | grep -q '"isSuccess":true'; then echo "FX STEPS LIVE"; else echo "== ROLLBACK"; pp fx_pp_revert.py; echo "after rollback: $(try $QT)"; exit 1; fi
else echo "FX STEPS NOT DEPLOYED"; exit 1; fi
