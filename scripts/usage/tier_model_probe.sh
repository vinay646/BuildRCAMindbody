#!/usr/bin/env bash
# Read-only: Mindbody_Tier_Selection_Model rules (Ultimate type) and all its links; other models linking MB-ULT products/groups
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
for v in $(sf data query --use-tooling-api -q "SELECT Id FROM ExpressionSetDefinitionVersion WHERE ExpressionSetDefinition.DeveloperName = 'Mindbody_Tier_Selection_Model'" --target-org target --json | jq -r '.result.records[].Id'); do
  echo "TIERCML $v"; sf api request rest "$API/tooling/sobjects/ExpressionSetDefinitionVersion/$v/ConstraintModel" --target-org target 2>&1 | grep -n -i -E "^type |relation|ResourceManagement|LeadManagement" | head -40 | sed 's/^/  /'
done
echo "TIERLINKS $(q "SELECT ConstraintModelTag, ConstraintModelTagType, ReferenceObjectId FROM ExpressionSetConstraintObj WHERE ExpressionSet.ApiName = 'Mindbody_Tier_Selection_Model'")"
echo "ULTREF $(q "SELECT ExpressionSet.ApiName, ConstraintModelTag, ConstraintModelTagType FROM ExpressionSetConstraintObj WHERE ReferenceObjectId IN ('01ti8000001c989AAA','0y7i80000000d1NAAQ','0y7i80000000jy1AAA','01ti8000001cWRJAA2','01ti8000001cWZNAA2')")"
