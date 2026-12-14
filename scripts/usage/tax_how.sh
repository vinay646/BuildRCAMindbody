#!/usr/bin/env bash
# READ ONLY: how QA calculates tax - engines, policies/treatments, adapter Apex (address handling), address fields on lines, sample order taxes
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "ENGINES $(q "SELECT Id, TaxEngineName, Status, TaxEngineProvider.DeveloperName, TaxEngineProvider.ApexAdapter.Name, SellerCode FROM TaxEngine")"
echo "POLICIES $(q "SELECT Name, Status, DefaultTaxTreatment.Name FROM TaxPolicy LIMIT 10")"
echo "TREATMENTS $(q "SELECT Name, Status, TaxEngine.TaxEngineName, LegalEntity.Name, TaxCode, IsTaxable FROM TaxTreatment LIMIT 15")"
echo "QLI ADDR FIELDS $(sf sobject describe --sobject QuoteLineItem --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Address|Ship|Tax|Street|City|Country";"i")) | .name]')"
echo "OI ADDR FIELDS $(sf sobject describe --sobject OrderItem --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Address|Ship|Tax|Street|City|Country";"i")) | .name]')"
echo "BS ADDR FIELDS $(sf sobject describe --sobject BillingSchedule --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Address|Ship|Tax";"i")) | .name]')"
echo "INVLINE ADDR FIELDS $(sf sobject describe --sobject InvoiceLine --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Address|Ship|Tax|Street|City|State|Country";"i")) | .name]')"
for c in $(sf data query --use-tooling-api --query "SELECT Name FROM ApexClass WHERE Name LIKE '%Tax%'" --target-org target --json | jq -r '.result.records[].Name'); do
  B=$(sf data query --use-tooling-api --query "SELECT Body FROM ApexClass WHERE Name='$c'" --target-org target --json | jq -r '.result.records[0].Body')
  echo "CLASS $c lines=$(echo "$B" | wc -l)"
  echo "$B" | grep -n -i -E "implements|address|ship|bill|state|country|city|postal|rate|legalentity" | head -40 | sed 's/^/  /'
done
echo "QUOTE TAX SAMPLE $(q "SELECT QuoteNumber, ShippingState, ShippingCity, BillingState, TotalTaxAmount FROM Quote WHERE TotalTaxAmount > 0 ORDER BY CreatedDate DESC LIMIT 3")"
echo "ORDER 370 TAX $(q "SELECT OrderNumber, ShippingState, BillingState, TotalTaxAmount, TotalAmount FROM Order WHERE OrderNumber IN ('00000370','00000403','00000404')")"
