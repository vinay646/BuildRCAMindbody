#!/usr/bin/env bash
# Read-only: currencies, rates, price book entries per currency, pricing setup
sf data query -q "SELECT IsoCode, ConversionRate, IsCorporate, IsActive, DecimalPlaces FROM CurrencyType" --target-org target 2>&1 | tail -7
sf data query -q "SELECT COUNT() FROM DatedConversionRate" --target-org target --json | jq -r '"dated rates: \(.result.totalSize // .message)"'
sf data query -q "SELECT Pricebook2.Name pb, CurrencyIsoCode cur, IsActive act, COUNT(Id) n FROM PricebookEntry GROUP BY Pricebook2.Name, CurrencyIsoCode, IsActive" --target-org target 2>&1 | tail -14
sf data query -q "SELECT COUNT(Id) n, CurrencyIsoCode FROM PricebookEntry WHERE Pricebook2.IsStandard = false AND IsActive = true GROUP BY CurrencyIsoCode" --target-org target 2>&1 | tail -6
sf data query -q "SELECT CurrencyIsoCode, COUNT(Id) n FROM Quote GROUP BY CurrencyIsoCode" --target-org target 2>&1 | tail -6
sf data query -q "SELECT Id, QuoteNumber, CurrencyIsoCode, Pricebook2.Name, TotalPrice, CreatedDate FROM Quote WHERE CurrencyIsoCode != 'USD' ORDER BY CreatedDate DESC LIMIT 5" --target-org target 2>&1 | tail -7
sf data query -q "SELECT Quote.QuoteNumber, Product2.ProductCode, CurrencyIsoCode, ListPrice, UnitPrice, PricebookEntry.CurrencyIsoCode FROM QuoteLineItem WHERE Quote.CurrencyIsoCode != 'USD' ORDER BY CreatedDate DESC LIMIT 6" --target-org target 2>&1 | tail -8
for o in PriceAdjustmentTier PriceAdjustmentSchedule AttributeBasedAdjustment BundleBasedAdjustment RateCardEntry ProductSellingModelOption; do sf data query -q "SELECT CurrencyIsoCode, COUNT(Id) n FROM $o GROUP BY CurrencyIsoCode" --target-org target --json | jq -c --arg o $o '{($o): [.result.records[]? | [.CurrencyIsoCode, .n]]}'; done
sf data query -q "SELECT ApiName, Status FROM ExpressionSetVersion WHERE ExpressionSetDefinition.ProcessType = 'Pricing' AND Status = 'Active'" --target-org target 2>&1 | tail -5
