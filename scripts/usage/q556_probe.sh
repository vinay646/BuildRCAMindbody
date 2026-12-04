#!/usr/bin/env bash
# Read-only: why quote 00000556 prices at zero
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
Q=$(q "SELECT Id, QuoteNumber, Name, Status, CurrencyIsoCode, Pricebook2Id, Pricebook2.Name, MB_FX_Rate__c, StartDate, RLM_TermMonths__c, Billing_Frequency__c, Location_count__c, Account.Name, CreatedDate, CreatedBy.Name, GrandTotal FROM Quote WHERE QuoteNumber = '00000556'")
echo "QUOTE $Q"; QID=$(echo "$Q" | jq -r '.[0].Id'); PB=$(echo "$Q" | jq -r '.[0].Pricebook2Id'); CUR=$(echo "$Q" | jq -r '.[0].CurrencyIsoCode')
echo "PB $(q "SELECT Name, MB_FX_Source_Pricebook__c, MB_FX_Source_Pricebook__r.Name, IsActive FROM Pricebook2 WHERE Id = '$PB'")"
L=$(q "SELECT Id, Product2Id, Product2.Name, Product2.ProductCode, ProductSellingModelId, ProductSellingModel.Name, PricebookEntryId, Quantity, UnitPrice, ListPrice, NetUnitPrice, TotalPrice, Discount, ParentQuoteLineItemId, StartDate, EndDate FROM QuoteLineItem WHERE QuoteId = '$QID' ORDER BY SortOrder")
echo "LINES $L"
for pbe in $(echo "$L" | jq -r '.[].PricebookEntryId' | sort -u | head -6); do echo "PBE $(q "SELECT Id, Pricebook2.Name, CurrencyIsoCode, UnitPrice, MB_USD_List_Price__c, ProductSellingModel.Name, IsActive FROM PricebookEntry WHERE Id = '$pbe'")"; done
TOP=$(echo "$L" | jq -r '[.[] | select(.ParentQuoteLineItemId == null)][0].Product2Id')
echo "ALLPBE_TOP $(q "SELECT Pricebook2.Name, CurrencyIsoCode, UnitPrice, MB_USD_List_Price__c, ProductSellingModel.Name, IsActive FROM PricebookEntry WHERE Product2Id = '$TOP' ORDER BY Pricebook2.Name, CurrencyIsoCode")"
echo "RATES $(q "SELECT IsoCode, ConversionRate, StartDate, NextStartDate FROM DatedConversionRate WHERE IsoCode = '$CUR' ORDER BY StartDate DESC LIMIT 3") CT $(q "SELECT IsoCode, ConversionRate, IsCorporate FROM CurrencyType WHERE IsoCode IN ('$CUR','USD')")"
echo "ERRLOG $(q "SELECT CreatedDate, ErrorMessage__c FROM Revenue_Transaction_Error_Log__c WHERE CreatedDate = TODAY ORDER BY CreatedDate DESC LIMIT 3" 2>/dev/null)"
echo "RTEL $(q "SELECT CreatedDate, ErrorMessage, PrimaryRecordId FROM RevenueTransactionErrorLog WHERE PrimaryRecordId = '$QID' ORDER BY CreatedDate DESC LIMIT 3")"
