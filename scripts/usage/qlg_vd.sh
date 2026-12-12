#!/usr/bin/env bash
# READ ONLY: compare volume/term inputs of the location-group quote vs a recently priced quote
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
F=$(sf sobject describe --sobject Quote --target-org target --json | jq -r '[.result.fields[] | select(.name|test("ocation|Term|Hierarch";"i")) | .name] | join(",")')
LF=$(sf sobject describe --sobject QuoteLineItem --target-org target --json | jq -r '[.result.fields[] | select(.name|test("ocation|Term|Hierarch|Volume|Tier";"i")) | .name] | join(",")')
echo "QFIELDS $F"; echo "LFIELDS $LF"
echo "TEST QUOTE $(q "SELECT Id, $F FROM Quote WHERE Id='0Q0i8000000Bd65CAC'")"
echo "TEST LINES $(q "SELECT Id, Product2.ProductCode, $LF FROM QuoteLineItem WHERE QuoteId='0Q0i8000000Bd65CAC'")"
P=$(q "SELECT QuoteId FROM QuoteLineItem WHERE NetUnitPrice != null AND Product2.ProductCode IN ('MB-ULT','MB-ACC') AND CreatedDate = LAST_N_DAYS:10 ORDER BY CreatedDate DESC LIMIT 1" | jq -r '.[0].QuoteId')
echo "PRICED QUOTE $(q "SELECT Id, Account.Name, $F FROM Quote WHERE Id='$P'")"
echo "PRICED LINES $(q "SELECT Id, Product2.ProductCode, NetUnitPrice, $LF FROM QuoteLineItem WHERE QuoteId='$P'")"
echo "ROOT ACCT $(q "SELECT Id, Name, Account_Level__c, Root_Account__c, Location_count__c FROM Account WHERE Id='001i800000DPZcbAAH'")"
