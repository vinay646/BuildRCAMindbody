#!/usr/bin/env bash
# Read-only: Type links of Mindbody Plans with the product they point to, and the RES-PAS port link details
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end)'; }
L=$(q "SELECT ConstraintModelTag, ReferenceObjectId FROM ExpressionSetConstraintObj WHERE ExpressionSetId = '9QLi800000078GzGAI' AND ConstraintModelTagType = 'Type'")
P=$(q "SELECT Id, ProductCode, IsActive FROM Product2 WHERE ProductCode LIKE 'MB-%'")
python3 - "$L" "$P" <<'P'
import json,sys
L=json.loads(sys.argv[1]); P={p['Id']:(p['ProductCode'],p['IsActive']) for p in json.loads(sys.argv[2])}
for l in L: print('TYPE', l['ConstraintModelTag'], P.get(l['ReferenceObjectId'], ('NOT A MB PRODUCT '+str(l['ReferenceObjectId']),)))
P
echo "RESPAS PRODUCTS $(q "SELECT Id, ProductCode, Name, IsActive FROM Product2 WHERE ProductCode LIKE 'MB-F-RES%' OR Name LIKE '%Pick-a-Spot%'")"
echo "ULT RESPAS PORT $(q "SELECT ConstraintModelTag, ReferenceObjectId FROM ExpressionSetConstraintObj WHERE ExpressionSetId = '9QLi800000078GzGAI' AND ConstraintModelTag LIKE '%resourcemanagement%'")"
echo "ULT RESPAS PRC $(q "SELECT Id, ChildProductId, ChildProduct.ProductCode, ProductComponentGroupId FROM ProductRelatedComponent WHERE ParentProduct.ProductCode = 'MB-ULT' AND ChildProduct.ProductCode LIKE 'MB-F-RES%'")"
