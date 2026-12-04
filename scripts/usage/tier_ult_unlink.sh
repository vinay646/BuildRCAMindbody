#!/usr/bin/env bash
# CHANGES the org: removes the inactive Mindbody_Tier_Selection_Model's links to Ultimate's two component groups (backup printed; restore with tier_ult_relink.sh)
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)]'; }
echo "TIERVER $(sf data query --use-tooling-api -q "SELECT VersionNumber, Status FROM ExpressionSetDefinitionVersion WHERE ExpressionSetDefinition.DeveloperName = 'Mindbody_Tier_Selection_Model'" --target-org target --json | jq -c '[.result.records[] | del(.attributes)]')"
B=$(q "SELECT Id, ExpressionSetId, ConstraintModelTag, ConstraintModelTagType, ReferenceObjectId FROM ExpressionSetConstraintObj WHERE ExpressionSet.ApiName = 'Mindbody_Tier_Selection_Model' AND ReferenceObjectId IN ('0y7i80000000d1NAAQ','0y7i80000000jy1AAA')")
echo "BACKUP $B"
for id in $(echo "$B" | jq -r '.[].Id'); do echo "DEL $id $(sf data delete record --sobject ExpressionSetConstraintObj --record-id $id --target-org target --json 2>&1 | jq -c '{status, message}')"; done
