#!/usr/bin/env bash
# Read-only: product family of the subscription products and the renewal flow status
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)]'; }
echo "FAMILIES $(q "SELECT Family, COUNT(Id) n FROM Product2 WHERE ProductCode LIKE 'MB-%' GROUP BY Family")"
echo "PLANS $(q "SELECT ProductCode, Family FROM Product2 WHERE ProductCode IN ('MB-STR','MB-ACC','MB-ULT','MB-ENT','MB-AIC','MB-APP','MB-TAM')" | jq -c '[.[] | [.ProductCode, .Family]]')"
echo "FLOW $(q "SELECT ApiName, IsActive FROM FlowDefinitionView WHERE ApiName = 'MB_Asset_Renewal_Term'")"
