#!/usr/bin/env bash
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
A=02ii8000000F8WjAAK
echo "ASSET $(q "SELECT Name, CreatedDate, Product2.ProductCode FROM Asset WHERE Id='$A'")"
OI=$(q "SELECT ReferenceEntityItemId FROM AssetActionSource WHERE AssetAction.AssetId='$A' LIMIT 1" | jq -r '.[0].ReferenceEntityItemId // empty')
echo "ORDER $(q "SELECT Order.OrderNumber, Order.Status, Order.ActivatedDate, ProductSellingModel.Name FROM OrderItem WHERE Id='$OI'")"
echo "TUE $(q "SELECT FIELDS(STANDARD) FROM TransactionUsageEntitlement WHERE AssetId='$A' LIMIT 5" | jq -c '[.[] | with_entries(select(.value != null and (.key|test("System|LastViewed|LastReferenced|IsDeleted|OwnerId|CreatedById|LastModifiedById")|not)))]')"
echo "TUE BY ACCOUNT $(q "SELECT Name, AssetId, EntitlementProcessingStatus, CreatedDate FROM TransactionUsageEntitlement WHERE AccountId='001i800000D2HgQAAV' ORDER BY CreatedDate DESC LIMIT 8" | jq -c '[.[] | [.Name, .AssetId, .EntitlementProcessingStatus, .CreatedDate[0:19]]]')"
echo "UEA BY ACCOUNT $(q "SELECT Name, GrantBindingTargetId, CreatedDate FROM UsageEntitlementAccount WHERE AccountId='001i800000D2HgQAAV' ORDER BY CreatedDate DESC" | jq -c '[.[] | [.Name, .GrantBindingTargetId, .CreatedDate[0:19]]]')"
echo "GRANTS $(q "SELECT Product.ProductCode, UsageResource.Code, Quantity, ProductSellingModel.Name FROM ProductUsageGrant WHERE Product.ProductCode='MB-SMS'" | jq -c '[.[] | [.Product.ProductCode, .UsageResource.Code, .Quantity, .ProductSellingModel.Name]]')"
echo "GRANT FIELDS $(q "SELECT FIELDS(STANDARD) FROM ProductUsageGrant WHERE Product.ProductCode='MB-SMS' LIMIT 3" | jq -c '[.[] | with_entries(select(.value != null and (.key|test("System|LastViewed|LastReferenced|IsDeleted|OwnerId|CreatedById|LastModifiedById|attributes")|not)))]')"
echo "RTEL $(q "SELECT CreatedDate, ErrorMessage, PrimaryRecordId FROM RevenueTransactionErrorLog WHERE CreatedDate = LAST_N_DAYS:2 ORDER BY CreatedDate DESC LIMIT 6" | jq -c '[.[] | [.CreatedDate[0:19], .PrimaryRecordId, (.ErrorMessage|tostring|.[0:300])]]')"
