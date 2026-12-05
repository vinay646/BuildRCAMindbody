#!/usr/bin/env bash
# Read-only: examples of step conditions (ExecuteOnConditionData / rules) and clone step Ids + dependencies
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "CONDS $(q "SELECT Id, Name, StepDefinitionGroup.Name, ExecuteOnConditionData, ResumeOnConditionData, ExecuteOnRuleId, IsSkipBranch FROM FulfillmentStepDefinition" | jq -c '[.[] | select(.ExecuteOnConditionData != null or .ExecuteOnRuleId != null or .ResumeOnConditionData != null)]' | head -c 3000)"
echo "CLONE $(q "SELECT Id, Name, StepType, StepDefinitionGroupId, DelayOf, CustomConfigParameter, FlowDefinitionName, AssignedToId FROM FulfillmentStepDefinition WHERE StepDefinitionGroupId IN ('13oi8000000213FAAQ','13oi8000000213GAAQ') ORDER BY StepDefinitionGroupId")"
echo "CDEPS $(q "SELECT Id, FulfillmentStepDefinitionId, FulfillmentStepDefinition.Name, DependsOnStepDefinitionId, DependsOnStepDefinition.Name, DependsOnStepDefinition.StepDefinitionGroupId FROM FulfillmentStepDependencyDef WHERE FulfillmentStepDefinition.StepDefinitionGroupId IN ('13oi8000000213FAAQ','13oi8000000213GAAQ')")"
echo "TPLIDS $(q "SELECT Id, Name, DeveloperName FROM EmailTemplate WHERE DeveloperName LIKE 'MB_Dunning%'")"
echo "QIDS $(q "SELECT Id, Name FROM Group WHERE Type = 'Queue' AND (Name LIKE 'Collections%' OR Name = 'DRO Fallout')")"
echo "CTXDEF $(sf sobject describe --sobject FulfillmentStepDefinition --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Condition|Rule")) | {n:.name, t:.type, len:.length, help:.inlineHelpText}]')"
