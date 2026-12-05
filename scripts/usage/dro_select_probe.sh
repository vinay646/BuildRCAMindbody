#!/usr/bin/env bash
# Read-only: where Billing orchestration picks its step definition groups (decision matrices, custom metadata, settings)
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message' | head -c 2500; }
echo "MATRICES $(q "SELECT Id, Name, UniqueName, Type FROM CalculationMatrix")"
for m in $(sf data query -q "SELECT Id FROM CalculationMatrix WHERE Name LIKE '%unning%' OR Name LIKE '%Orchestr%' OR Name LIKE '%Billing%' OR Name LIKE '%Fulfil%' OR Name LIKE '%Decompos%'" --target-org target --json | jq -r '.result.records[].Id'); do
  echo "MATRIX $m $(q "SELECT Name, VersionNumber, IsEnabled, StartDateTime FROM CalculationMatrixVersion WHERE CalculationMatrixId = '$m'")"
  echo "ROWS $m $(q "SELECT InputData, OutputData FROM CalculationMatrixRow WHERE CalculationMatrixVersion.CalculationMatrixId = '$m' LIMIT 20")"
done
echo "ROWREF $(q "SELECT CalculationMatrixVersion.CalculationMatrix.Name, InputData, OutputData FROM CalculationMatrixRow WHERE OutputData LIKE '%13oi%' OR OutputData LIKE '%Risk%' OR InputData LIKE '%Risk%' LIMIT 20")"
echo "CMDT $(sf data query --use-tooling-api -q "SELECT QualifiedApiName, NamespacePrefix FROM EntityDefinition WHERE QualifiedApiName LIKE '%__mdt' AND (QualifiedApiName LIKE '%unning%' OR QualifiedApiName LIKE '%Orch%' OR QualifiedApiName LIKE '%Fulfil%')" --target-org target --json | jq -c '[.result.records[].QualifiedApiName]')"
echo "DECOMP $(sf sobject list --sobject all --target-org target --json | jq -c '[.result[] | select(test("(?i)decompos|orchestrationrule|fulfillmentrule|stepgroupselect|FulfillmentWorkspace"))]')"
echo "GROUPF $(sf sobject describe --sobject FulfillmentStepDefinitionGroup --target-org target --json | jq -c '[.result.fields[] | {n:.name,t:.type,p:([.picklistValues[]?.value]|join("|"))}]')"
echo "EXPSETS $(q "SELECT ApiName, UsageType FROM ExpressionSet WHERE ApiName LIKE '%unning%' OR ApiName LIKE '%Orch%' OR UsageType LIKE '%Fulfil%' OR UsageType LIKE '%Billing%'")"
