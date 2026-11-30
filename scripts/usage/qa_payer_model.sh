#!/usr/bin/env bash
# Read-only: finds the payer model in the org under any name (fields, validation rules, flows, Apex)
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)]'; }
t() { sf data query --use-tooling-api --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end)'; }
for o in Account Opportunity Quote Order; do
  echo "$o FIELDS $(sf sobject describe --sobject $o --target-org target --json | jq -c '[.result.fields[] | select(.custom and (.name+.label|test("pay|bill|parent|hierarch|root|level|override";"i"))) | [.name,.label,.type,(.referenceTo|join("/")),([.picklistValues[]?.value]|join("|")),(.calculatedFormula // "" | .[0:120])]]')"
done
echo "VALIDATION $(t "SELECT EntityDefinition.QualifiedApiName, ValidationName, Active, ErrorMessage FROM ValidationRule WHERE ValidationName LIKE '%ay%' OR ValidationName LIKE '%arent%' OR ValidationName LIKE '%ill%' OR ValidationName LIKE '%Override%'")"
echo "FLOWS $(q "SELECT ApiName, Label, ProcessType, TriggerType, TriggerObjectOrEvent.QualifiedApiName, IsActive FROM FlowDefinitionView WHERE (Label LIKE '%ay%' OR Label LIKE '%arent%' OR Label LIKE '%ierarch%' OR Label LIKE '%ill%' OR ApiName LIKE '%ayer%' OR ApiName LIKE '%ierarch%')")"
echo "APEX $(t "SELECT Name, Status FROM ApexClass WHERE Name LIKE '%ayer%' OR Name LIKE '%ierarch%' OR Name LIKE '%Account%'")"
echo "TRIGGERS $(t "SELECT Name, TableEnumOrId, Status FROM ApexTrigger WHERE TableEnumOrId IN ('Account','Quote','Order','Opportunity')")"
echo "SAMPLE $(q "SELECT Name, ParentId, Account_Level__c FROM Account WHERE ParentId != null LIMIT 3")"
