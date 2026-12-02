#!/usr/bin/env bash
# Read-only: where QA's constraint model CML is stored (versions and blob fields)
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] else .message end'; }
S=$(q "SELECT Id, Name, ApiName FROM ExpressionSet WHERE InterfaceSourceType = 'Constraint'"); echo "SETS $S"
echo "VERSIONS $(q "SELECT Id, ApiName, VersionNumber, IsActive, ExpressionSetId FROM ExpressionSetVersion WHERE ExpressionSet.InterfaceSourceType = 'Constraint'")"
echo "ESV BLOB FIELDS $(sf sobject describe --sobject ExpressionSetVersion --target-org target --json | jq -c '[.result.fields[] | select(.type=="base64" or (.name|test("Constraint|Cml|Model";"i"))) | [.name,.type,.updateable]]')"
echo "CML OBJECTS $(sf sobject list --target-org target --json | jq -c '[.result[] | select(test("Constraint|Cml";"i"))]')"
