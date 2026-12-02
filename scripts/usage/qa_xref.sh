#!/usr/bin/env bash
# Read-only: price book on renewal quotes, their lines and their opportunities
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end) else .message end'; }
for n in 00000471 00000435 00000395; do
echo "Q $n $(q "SELECT Pricebook2.Name, Opportunity.Pricebook2.Name, CurrencyIsoCode, Opportunity.CurrencyIsoCode FROM Quote WHERE QuoteNumber = '$n'") LINES $(q "SELECT PricebookEntry.Pricebook2.Name, COUNT(Id) n FROM QuoteLineItem WHERE Quote.QuoteNumber = '$n' GROUP BY PricebookEntry.Pricebook2.Name")"
done
