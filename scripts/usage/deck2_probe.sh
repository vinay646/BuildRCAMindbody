#!/usr/bin/env bash
# Read-only: facts for the pricing / process deck (QA)
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
t() { sf data query --use-tooling-api --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
echo "TIERS $(q "SELECT PriceAdjustmentSchedule.Name s, LowerBound, UpperBound, TierType, TierValue FROM PriceAdjustmentTier WHERE CurrencyIsoCode = 'USD' ORDER BY PriceAdjustmentSchedule.Name, LowerBound")"
echo "SCHEDULES $(q "SELECT Name, ScheduleType, AdjustmentMethod, Description, IsActive FROM PriceAdjustmentSchedule")"
echo "PROMOS $(q "SELECT Name, Code__c, IsActive, StartDateTime, EndDateTime, Description FROM Promotion LIMIT 10" 2>/dev/null)"
echo "PROMOS2 $(q "SELECT Name, IsActive, Description FROM Promotion LIMIT 10")"
echo "COUPONS $(q "SELECT Name, CouponCode, Status FROM Coupon LIMIT 10")"
echo "VR $(t "SELECT ValidationName, EntityDefinition.QualifiedApiName, Active, ErrorMessage FROM ValidationRule WHERE EntityDefinition.QualifiedApiName IN ('Opportunity','Quote','QuoteLineItem','Order') AND Active = true")"
echo "RAMP $(q "SELECT Id, QuoteNumber, Name, Status, GrandTotal FROM Quote WHERE Id IN (SELECT QuoteId FROM QuoteLineItem WHERE QuoteLineGroupId != null) ORDER BY LastModifiedDate DESC LIMIT 5")"
echo "RAMP2 $(q "SELECT Id, Name, QuoteId, Quote.QuoteNumber FROM QuoteLineGroup ORDER BY CreatedDate DESC LIMIT 5")"
echo "RECO $(q "SELECT Id, QuoteNumber, MB_Recommend_TAM__c, MB_Recommend_DCV__c, MB_Recommend_ENT__c, Status FROM Quote WHERE (MB_Recommend_TAM__c = true OR MB_Recommend_DCV__c = true OR MB_Recommend_ENT__c = true) ORDER BY LastModifiedDate DESC LIMIT 5")"
echo "COUPONQ $(q "SELECT Id, QuoteNumber, Coupon_Code__c, GrandTotal FROM Quote WHERE Coupon_Code__c != null ORDER BY LastModifiedDate DESC LIMIT 5" 2>/dev/null)"
echo "PROMOLINES $(q "SELECT QuoteId, Quote.QuoteNumber, Product2.Name, UnitPrice, NetUnitPrice FROM QuoteLineItem WHERE Promotion_Applied__c = true ORDER BY LastModifiedDate DESC LIMIT 5" 2>/dev/null)"
echo "MANUAL $(q "SELECT QuoteId, Quote.QuoteNumber, Product2.Name, Discount, UnitPrice, NetUnitPrice FROM QuoteLineItem WHERE Discount > 0 ORDER BY LastModifiedDate DESC LIMIT 5")"
echo "VOLUME $(q "SELECT QuoteId, Quote.QuoteNumber, Quote.Location_count__c, Product2.Name, Quantity, UnitPrice, NetUnitPrice FROM QuoteLineItem WHERE Quote.Location_count__c >= 5 AND UnitPrice > 0 ORDER BY LastModifiedDate DESC LIMIT 5")"
echo "APPROVALQ $(q "SELECT Id, QuoteNumber, Status, ApprovalStatus__c FROM Quote WHERE Status IN ('In Review','Approved','Rejected') ORDER BY LastModifiedDate DESC LIMIT 5" 2>/dev/null)"
echo "APPFLOWS $(t "SELECT DeveloperName, ActiveVersionId FROM FlowDefinition WHERE DeveloperName LIKE '%pprov%'")"
echo "QFIELDS $(sf sobject describe -s Quote --target-org target --json | jq -c '[.result.fields[] | select(.custom) | .name]')"
echo "OFIELDS $(sf sobject describe -s Opportunity --target-org target --json | jq -c '[.result.fields[] | select(.custom) | .name]')"
echo "AFIELDS $(sf sobject describe -s Account --target-org target --json | jq -c '[.result.fields[] | select(.custom) | "\(.name):\(.label)"]')"
echo "PRODUCTS $(q "SELECT Product2.Name, Product2.ProductCode, Product2.Family, ProductSellingModel.Name, UnitPrice FROM PricebookEntry WHERE Pricebook2.Name = 'North America & Asia (USD)' AND IsActive = true AND UnitPrice > 0 ORDER BY Product2.Family, UnitPrice")"
