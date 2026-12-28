#!/usr/bin/env bash
# READ ONLY
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[] | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR: " + .message) end'; }
echo "CAT $(q "SELECT Product.ProductCode, Product.IsActive, ProductCategory.Name, ProductCategory.Catalog.Name, LastModifiedBy.Name, LastModifiedDate FROM ProductCategoryProduct WHERE Product.ProductCode IN ('MB-ACC','MB-ULT','MB-ENT','MB-STR') ORDER BY Product.ProductCode")"
echo "ULT $(q "SELECT ProductCode, IsActive, LastModifiedBy.Name, LastModifiedDate FROM Product2 WHERE ProductCode='MB-ULT'")"
