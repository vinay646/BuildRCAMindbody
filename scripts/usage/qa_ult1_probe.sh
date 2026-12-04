#!/usr/bin/env bash
# Read-only: diagnose "Unable to find a relation in type 'Ultimate_1' ... referenceId 0dSi80000001JLeEAM"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
qt() { sf data query --use-tooling-api --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
echo "PRC $(q "SELECT Id, ParentProduct.ProductCode, ParentProduct.Name, ChildProduct.ProductCode, ChildProduct.Name, ProductComponentGroup.Name, ProductRelationshipType.Name, IsComponentRequired, Quantity, CreatedDate, LastModifiedDate FROM ProductRelatedComponent WHERE Id = '0dSi80000001JLeEAM'")"
echo "ULT_PRC $(q "SELECT Id, ChildProduct.ProductCode, ProductComponentGroup.Name, CreatedDate FROM ProductRelatedComponent WHERE ParentProduct.ProductCode = 'MB-ULT' ORDER BY CreatedDate")"
echo "MODELS $(q "SELECT Id, Name, ApiName, InterfaceSourceType FROM ExpressionSet WHERE InterfaceSourceType = 'Constraint'")"
echo "VERSIONS $(qt "SELECT Id, DeveloperName, VersionNumber, Status, ExpressionSetDefinition.DeveloperName, LastModifiedDate FROM ExpressionSetDefinitionVersion WHERE ExpressionSetDefinition.DeveloperName LIKE '%Mindbody%' OR ExpressionSetDefinition.DeveloperName LIKE '%Plan%' OR ExpressionSetDefinition.DeveloperName LIKE '%Ult%'")"
echo "LINKS_REF $(q "SELECT ExpressionSet.ApiName, ConstraintModelTag, ConstraintModelTagType, ReferenceObjectId FROM ExpressionSetConstraintObj WHERE ReferenceObjectId = '0dSi80000001JLeEAM'")"
echo "LINKS_ULT $(q "SELECT ExpressionSet.ApiName, ConstraintModelTag, ConstraintModelTagType, ReferenceObjectId FROM ExpressionSetConstraintObj WHERE ConstraintModelTag LIKE 'ult%' OR ConstraintModelTag LIKE 'Ultimate%'")"
echo "LINKS_ALLCOUNT $(q "SELECT ExpressionSet.ApiName a, ConstraintModelTagType t, COUNT(Id) n FROM ExpressionSetConstraintObj GROUP BY ExpressionSet.ApiName, ConstraintModelTagType")"
for v in $(qt "SELECT Id FROM ExpressionSetDefinitionVersion WHERE Status = 'Active' AND ExpressionSetDefinition.DeveloperName LIKE '%Mindbody%'" | jq -r '.[].Id'); do
 echo "== CML $v"; sf api request rest "/services/data/v$ORG_API/tooling/sobjects/ExpressionSetDefinitionVersion/$v/ConstraintModel" --target-org target 2>&1 | grep -n -i -E "type Ultimate|relation|Ultimate_1|ResourceManagement" | head -40
done
