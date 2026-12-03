#!/usr/bin/env bash
# Read-only: price book entry decision table definition and pricing context attributes for currency / list price
R=$(pwd); T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
sf project retrieve start --metadata "DecisionTable:Price_Book_Entry_Decision_Table_v2" --target-org target --json > r.json 2>&1; jq -c '[.result.files[]? | .fullName + " " + .state]' r.json
f=$(find . -name 'Price_Book_Entry_Decision_Table_v2*' | head -1); sed 's/^ *//' "$f" | tr -d '\n' | cut -c1-5000; echo
sf data query -q "SELECT Id, DeveloperName, Status, SourceObject, SourceCriteria, SourceconditionLogic, Type FROM DecisionTable WHERE DeveloperName LIKE 'Price_Book%' OR DeveloperName LIKE 'MB_%'" --target-org target 2>&1 | tail -6
sf project retrieve start --metadata "ContextDefinition:RLM_SalesTransactionContext" --target-org target --json >/dev/null 2>&1
c=$(find . -name 'RLM_SalesTransactionContext*.xml' | head -1); grep -o '<title>[A-Za-z_]*\(Currency\|ListPrice\|Rate\)[A-Za-z_]*</title>' "$c" | sort | uniq -c | head -20
