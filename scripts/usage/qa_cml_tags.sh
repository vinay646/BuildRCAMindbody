#!/usr/bin/env bash
# Read-only: relation links of Mindbody Plans whose referenced bundle component no longer exists, with the current component Id
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end)'; }
L=$(q "SELECT Id, ConstraintModelTag, ConstraintModelTagType, ReferenceObjectId FROM ExpressionSetConstraintObj WHERE ExpressionSetId = '9QLi800000078GzGAI' AND ConstraintModelTagType = 'Port'")
P=$(q "SELECT Id, ParentProduct.ProductCode, ChildProduct.ProductCode FROM ProductRelatedComponent WHERE ParentProduct.ProductCode IN ('MB-STR','MB-ACC','MB-ULT','MB-ENT','MB-APP')")
echo "TYPES $(q "SELECT ConstraintModelTagType, COUNT(Id) n FROM ExpressionSetConstraintObj WHERE ExpressionSetId = '9QLi800000078GzGAI' GROUP BY ConstraintModelTagType")"
python3 - "$L" "$P" <<'P'
import json,sys
L=json.loads(sys.argv[1]); P=json.loads(sys.argv[2]); ids={p['Id']:(p['ParentProduct']['ProductCode'],(p.get('ChildProduct') or {}).get('ProductCode')) for p in P}
for l in L:
    print('PORT', l['ConstraintModelTag'], 'OK' if l['ReferenceObjectId'] in ids else 'STALE '+l['ReferenceObjectId'], ids.get(l['ReferenceObjectId'],''))
P
