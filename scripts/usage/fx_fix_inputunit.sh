#!/usr/bin/env bash
# CHANGES the org: input unit price filter also takes lines at 0 (rollback on error); reprices GBP quotes and checks a USD quote
R=$(pwd); API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
try() { sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"catalogRatesPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"d\",\"records\":[{\"referenceId\":\"q\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$1\"},\"Description\":null}}]}}" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'; }
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target --json >/dev/null 2>&1
F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1); cp "$F" $T/backup.xml
deploy() { rm -rf d; mkdir -p d/expressionSetDefinition; cp "$1" d/expressionSetDefinition/RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml
  VID=$(sf data query -q "SELECT Id FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' AND IsActive = true" --target-org target --json | jq -r '.result.records[0].Id')
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=false' --target-org target --json >/dev/null
  sf project deploy start --source-dir d --target-org target --wait 30 --json > pd.json 2>&1; jq -c '{status: .result.status, errors: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}' pd.json
  sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=true' --target-org target --json | jq -c '{reactivated: .status}'
  sf api request rest "$API/connect/core-pricing/sync/syncData" --target-org target >/dev/null 2>&1; sleep 20; grep -q '"status": *"Succeeded"' pd.json; }
python3 "$R/scripts/usage/py/pp_inputunit_zero.py" "$F" $T/new.xml || exit 1
diff <(tr -s ' \n' < $T/backup.xml) <(tr -s ' \n' < $T/new.xml) | head -30
GBP=0Q0i80000009jKTCAY
USDQ=$(q "SELECT Id FROM Quote WHERE CurrencyIsoCode = 'USD' AND Status = 'Draft' AND LineItemCount > 0 AND CalculationStatus IN ('CompletedWithPricing','CompletedWithTax') ORDER BY LastModifiedDate DESC LIMIT 1" | jq -r '.[0].Id')
echo "USD before $(q "SELECT QuoteNumber, TotalPrice FROM Quote WHERE Id = '$USDQ'")"
if deploy $T/new.xml; then
  r=$(try $GBP); u=$(try $USDQ); sleep 10; echo "CHECK gbp $r usd $u"
  if ! echo "$r$u" | grep -q '"isSuccess":true.*"isSuccess":true'; then echo ROLLBACK; deploy $T/backup.xml; exit 1; fi
else echo "NOT DEPLOYED - restoring"; deploy $T/backup.xml; exit 1; fi
echo "GBP 00000556 $(q "SELECT Product2.ProductCode, ListPrice, UnitPrice, NetUnitPrice FROM QuoteLineItem WHERE QuoteId = '$GBP' AND ParentQuoteLineItemId = null") total $(q "SELECT GrandTotal FROM Quote WHERE Id = '$GBP'")"
echo "USD after $(q "SELECT QuoteNumber, TotalPrice FROM Quote WHERE Id = '$USDQ'")"
for n in 00000560 00000561; do Q=$(q "SELECT Id FROM Quote WHERE QuoteNumber = '$n'" | jq -r '.[0].Id'); try $Q >/dev/null; sleep 6; echo "GBP $n $(q "SELECT CurrencyIsoCode, GrandTotal FROM Quote WHERE Id = '$Q'")"; done
