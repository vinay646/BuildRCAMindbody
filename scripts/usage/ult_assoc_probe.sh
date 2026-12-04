#!/usr/bin/env bash
# Read-only: compare Ultimate's Pick-a-Spot / Lead components and groups with Accelerate and Enterprise; links on them
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
F=$(sf sobject describe --sobject ProductComponentGroup --target-org target --json | jq -r '[.result.fields[] | select(.type!="address" and .type!="location") | .name] | join(", ")')
echo "GROUPS $(q "SELECT $F FROM ProductComponentGroup WHERE ParentProduct.ProductCode IN ('MB-ACC','MB-ULT','MB-ENT')")"
P=$(sf sobject describe --sobject ProductRelatedComponent --target-org target --json | jq -r '[.result.fields[] | .name] | join(", ")')
echo "PRC $(q "SELECT $P FROM ProductRelatedComponent WHERE ChildProduct.ProductCode IN ('MB-F-RES-PAS','MB-F-LEAD-CDB','MB-F-REP')")"
echo "LINKS $(q "SELECT ExpressionSet.ApiName, ConstraintModelTag, ConstraintModelTagType, ReferenceObjectId FROM ExpressionSetConstraintObj WHERE ConstraintModelTag LIKE '%resourcemanagement%' OR ConstraintModelTag LIKE '%leadmanagement%' OR ConstraintModelTag LIKE 'ResourceManagement%' OR ConstraintModelTag LIKE 'LeadManagement%'")"
echo "VERS $(sf data query --use-tooling-api -q "SELECT Id, VersionNumber, Status, LastModifiedDate FROM ExpressionSetDefinitionVersion WHERE ExpressionSetDefinition.DeveloperName = 'Mindbody_Plans'" --target-org target --json | jq -c '[.result.records[] | del(.attributes)]')"
