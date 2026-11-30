#!/usr/bin/env bash
# Read-only: usage grants, their status and what they hang on
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] else .message end'; }
echo "GRANT FIELDS $(sf sobject describe --sobject ProductUsageGrant --target-org target --json | jq -c '[.result.fields[] | select(.name|test("^(Id|IsDeleted|SystemModstamp|CreatedById|LastModifiedById|LastViewedDate|LastReferencedDate|OwnerId)$")|not) | [.name,.type,.nillable,.updateable,([.picklistValues[]?.value]|join("|"))]]')"
echo "GRANTS $(q "SELECT Id, ProductUsageGrantNum, Label, Status, Type, Quantity, UnitOfMeasure.Name, Product.ProductCode, UsageRsrc.Code, UsageDefinitionProduct.ProductCode, ProductSellingModel.Name, ValidityPeriodTerm, ValidityPeriodUnit, RenewalPolicyId, RolloverPolicyId, EffectiveStartDate, EffectiveEndDate, CreatedDate, CreatedBy.Name FROM ProductUsageGrant")"
echo "PUR $(q "SELECT Id, Product.ProductCode, UsageResource.Code, Status, EffectiveStartDate FROM ProductUsageResource WHERE Product.ProductCode LIKE 'MB-%'")"
echo "TRY $(sf apex run --file scripts/usage/apex/grant_try.apex --target-org target --json 2>&1 | jq -r ".result.logs // .message" | grep USER_DEBUG | grep -o "GRT .*" | tr "\n" " ")"
echo "RATE SMS TIER $(q "SELECT RateCard.Name, RateCardType, Status, Rate, UsageResource.Code FROM RateCardEntry WHERE Product.ProductCode = 'MB-SMS'")"
