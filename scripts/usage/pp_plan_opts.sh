#!/usr/bin/env bash
# Read-only: procedure plan options (which expression set each section runs)
for o in ProcedurePlanOption ProcedurePlanCriterion; do
 F=$(sf sobject describe --sobject $o --target-org target --json 2>/dev/null | jq -r '[.result.fields[].name] | join(", ")')
 echo "FIELDS $o $F"
 [ -n "$F" ] && echo "ROWS $o $(sf data query -q "SELECT $F FROM $o" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)] // .message')"
done
echo "ESET $(sf data query -q "SELECT Id, ApiName, Name FROM ExpressionSet WHERE ApiName LIKE '%Pricing%'" --target-org target --json | jq -c '[.result.records[] | del(.attributes)]')"
echo "ESDEF $(sf data query --use-tooling-api -q "SELECT Id, DeveloperName FROM ExpressionSetDefinition WHERE DeveloperName LIKE '%Pricing%'" --target-org target --json | jq -c '[.result.records[] | del(.attributes)]')"
