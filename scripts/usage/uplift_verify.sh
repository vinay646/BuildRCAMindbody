#!/usr/bin/env bash
# READ ONLY: confirm single uplift on renewal quotes
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
for A in "Kori Skinner Acc" "Hails Alex Acc" "Test Contract Acc 2" "Ricky Floyd LTD"; do
  echo "ASSET $A $(q "SELECT Product2.ProductCode, CurrentMrr, UnitPriceUplift FROM Asset WHERE Account.Name = '$A' AND Product2.ProductCode IN ('MB-ACC','MB-ULT','MB-STR','MB-ENT')")"
  echo "RENEWAL $A $(q "SELECT Quote.QuoteNumber, Quote.Status, Product2.ProductCode, UnitPrice, NetUnitPrice, UnitPriceUplift, PriceRevisionPolicyId FROM QuoteLineItem WHERE Quote.Account.Name = '$A' AND Quote.OriginalActionType = 'Renew' AND Product2.ProductCode IN ('MB-ACC','MB-ULT','MB-STR','MB-ENT') ORDER BY Quote.CreatedDate DESC LIMIT 3")"
done
