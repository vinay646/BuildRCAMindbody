#!/usr/bin/env bash
# Read-only: current bundle components of the Mindbody plans and Branded app in the org
sf data query --query "SELECT ParentProduct.ProductCode, ChildProduct.ProductCode, ProductComponentGroup.Name FROM ProductRelatedComponent WHERE ParentProduct.ProductCode IN ('MB-STR','MB-ACC','MB-ULT','MB-ENT','MB-APP') ORDER BY ParentProduct.ProductCode, ChildProduct.ProductCode" --target-org target --json | jq -r '.result.records[] | "BUNDLE \(.ParentProduct.ProductCode) \(.ChildProduct.ProductCode // "-") \(.ProductComponentGroup.Name // "-")"'
