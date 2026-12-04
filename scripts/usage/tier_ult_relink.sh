#!/usr/bin/env bash
# CHANGES the org: restores the Mindbody_Tier_Selection_Model links to Ultimate's two component groups
S=$(sf data query -q "SELECT Id FROM ExpressionSet WHERE ApiName = 'Mindbody_Tier_Selection_Model'" --target-org target --json | jq -r '.result.records[0].Id')
for p in "UltimateGroupChildComponentsGroup 0y7i80000000d1NAAQ" "UltimateAddOnsGroup 0y7i80000000jy1AAA"; do set -- $p
 echo "ADD $1 $(sf data create record --sobject ExpressionSetConstraintObj --values "ExpressionSetId=$S ConstraintModelTag=$1 ConstraintModelTagType=Group ReferenceObjectId=$2" --target-org target --json 2>&1 | jq -c '{status, message}')"; done
