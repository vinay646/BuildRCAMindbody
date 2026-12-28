#!/usr/bin/env bash
# READ ONLY
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
ACC=001i800000DPZcbAAH
echo "ROOT ASSETS $(q "SELECT Id, Product2.ProductCode, CurrentQuantity, LifecycleStartDate, CreatedDate, CreatedBy.Name FROM Asset WHERE AccountId='$ACC' AND ParentId = null")"
echo "ACTIONS $(q "SELECT Asset.Product2.ProductCode, AssetId, Category, ActionDate, QuantityChange FROM AssetAction WHERE Asset.AccountId='$ACC' AND Asset.ParentId = null ORDER BY ActionDate")"
echo "SOURCES $(q "SELECT AssetAction.AssetId, ReferenceEntityItemId, StartDate, EndDate, Quantity, ProductSellingModel.Name, ProductSellingModel.SellingModelType FROM AssetActionSource WHERE AssetAction.Asset.AccountId='$ACC' AND AssetAction.Asset.ParentId = null")"
echo "AMEND QUOTES $(q "SELECT QuoteNumber, Name, Status, CalculationStatus, CreatedDate, CreatedBy.Name FROM Quote WHERE AccountId='$ACC' AND OriginalActionType='Amend' ORDER BY CreatedDate DESC LIMIT 6")"
echo "RECENT AMEND QUOTES ALL $(q "SELECT QuoteNumber, Account.Name, Status, CalculationStatus, CreatedDate, CreatedBy.Name FROM Quote WHERE OriginalActionType='Amend' AND CreatedDate = LAST_N_DAYS:4 ORDER BY CreatedDate DESC LIMIT 8")"
echo "RTEL $(q "SELECT Name, ErrorMessage, CreatedDate FROM RevenueTransactionErrorLog ORDER BY CreatedDate DESC LIMIT 5")"
echo "FLOWS $(sf data query --use-tooling-api --query "SELECT Definition.DeveloperName, VersionNumber, LastModifiedBy.Name, LastModifiedDate, ProcessType FROM Flow WHERE Status = 'Active' AND LastModifiedDate = LAST_N_DAYS:10 AND (Definition.DeveloperName LIKE '%Amend%' OR Definition.DeveloperName LIKE '%Asset%' OR Definition.DeveloperName LIKE '%Swap%' OR Definition.DeveloperName LIKE '%Upgrade%' OR Definition.DeveloperName LIKE '%Downgrade%' OR Definition.DeveloperName LIKE '%Quote_Line%')" --target-org target --json | jq -c '[.result.records[] | {n: .Definition.DeveloperName, v: .VersionNumber, by: .LastModifiedBy.Name, d: .LastModifiedDate[0:16], t: .ProcessType}]')"
