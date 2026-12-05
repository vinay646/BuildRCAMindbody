#!/usr/bin/env bash
# Read-only: what of the dunning build guide exists in QA
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message' 2>/dev/null | head -c 1500; }
qt() { sf data query --use-tooling-api --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message' 2>/dev/null | head -c 1500; }
echo "OBJS $(sf sobject list --sobject all --target-org target --json | jq -c '[.result[] | select(test("(?i)^(Fulfillment|Orchestration|PaymentRetry|PaymentPromise|PaymentLink|BillingDispute|Dispute|DunningEmail|CollectionPlan)") and (test("(Share|Feed|History|ChangeEvent)$")|not))]')"
echo "WORKSPACES $(q "SELECT Id, Name, UsageType, IsActive FROM FulfillmentWorkspace" ) | $(q "SELECT Name, UsageType, Status FROM FulfillmentStepDefinitionGroup LIMIT 10")"
echo "STEPDEFS $(q "SELECT Name, StepType, FulfillmentStepDefinitionGroup.Name FROM FulfillmentStepDefinition WHERE FulfillmentStepDefinitionGroup.UsageType = 'Billing' LIMIT 30")"
echo "ORCHPLANS $(q "SELECT COUNT(Id) c FROM FulfillmentPlan WHERE UsageType = 'Billing'") all $(q "SELECT UsageType, COUNT(Id) c FROM FulfillmentPlan GROUP BY UsageType")"
echo "OWEA $(q "SELECT Address, DisplayName FROM OrgWideEmailAddress")"
echo "PERMSETS $(q "SELECT PermissionSet.Name, COUNT(Id) c FROM PermissionSetAssignment WHERE PermissionSet.Name LIKE '%Billing%' OR PermissionSet.Name LIKE '%DRO%' OR PermissionSet.Name LIKE '%Orchestrat%' OR PermissionSet.Name LIKE '%Collection%' OR PermissionSet.Name LIKE '%Dunning%' GROUP BY PermissionSet.Name")"
echo "QA_CP_ACTIONS $(qt "SELECT DeveloperName, MasterLabel, Type FROM QuickActionDefinition WHERE SobjectType = 'CollectionPlan'")"
echo "APPS $(q "SELECT Label, Name FROM AppMenuItem WHERE Label LIKE '%Collection%' OR Label LIKE '%Orchestrat%' OR Label LIKE '%Billing%'")"
echo "PAYTERMS $(q "SELECT Name, Status FROM PaymentTerm") billingprofiles_without_term $(q "SELECT COUNT(Id) c FROM BillingAccount WHERE PaymentTermId = null") total $(q "SELECT COUNT(Id) c FROM BillingAccount")"
echo "RISK $(sf sobject describe --sobject CollectionPlan --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Risk|Segment|Status")) | {n:.name, v:[.picklistValues[]?.value]}]')"
echo "TEMPLATES $(q "SELECT Name, Folder.Name, UiType, IsActive FROM EmailTemplate WHERE Name LIKE '%unning%' OR Name LIKE '%eminder%' OR Name LIKE '%Final%' OR Folder.Name LIKE '%unning%' OR Name LIKE '%Overdue%'")"
echo "QUEUES $(q "SELECT Name, DeveloperName FROM Group WHERE Type = 'Queue' AND (Name LIKE '%Collection%' OR Name LIKE '%Fallout%' OR Name LIKE '%DRO%')")"
echo "RETRY $(q "SELECT Id, Name FROM PaymentRetryRuleSet" ) $(q "SELECT Id, Name FROM PaymentRetryRule LIMIT 5")"
echo "DISPUTE $(q "SELECT Id FROM BillingDispute LIMIT 1") $(q "SELECT DeveloperName, SobjectType FROM RecordType WHERE Name LIKE '%Dispute%'")"
echo "PROMISES $(q "SELECT COUNT(Id) c FROM PaymentPromise" ) $(q "SELECT COUNT(Id) c FROM CollectionPlanPaymentPromise")"
echo "FLOWS $(q "SELECT ApiName, IsActive, ProcessType, LastModifiedBy.Name FROM FlowDefinitionView WHERE ApiName LIKE '%unning%' OR ApiName LIKE '%Collection%' OR ApiName LIKE '%Orchestrat%' OR Label LIKE '%Dunning%'")"
echo "HIST $(qt "SELECT QualifiedApiName, IsFieldHistoryTracked FROM FieldDefinition WHERE EntityDefinition.QualifiedApiName = 'CollectionPlan' AND QualifiedApiName IN ('Status','OverdueRiskIndicator')")"
echo "SETTINGS"; T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p; sf project retrieve start --metadata "BillingSettings" "RevenueManagementSettings" "IndustriesSettings" --target-org target --json >/dev/null 2>&1; for f in $(find . -name "*.settings-meta.xml"); do echo "  $(basename $f): $(grep -i -o -E '<[a-zA-Z]*(Dunning|Collection|Orchestr|Fulfil|PayNow|Payment|Dispute|Retry|FutureDated)[a-zA-Z]*>[^<]*' $f | tr '\n' ' ' | head -c 900)"; done
