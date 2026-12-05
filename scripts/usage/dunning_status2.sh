#!/usr/bin/env bash
# Read-only: DRO workspaces / step definitions for Billing, billing orchestration plans, templates, settings, perm sets
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message' 2>/dev/null | head -c 2500; }
for o in FulfillmentWorkspace FulfillmentStepDefinitionGroup FulfillmentStepDefinition FulfillmentFalloutRule FulfillmentStepJeopardyRule; do F=$(sf sobject describe --sobject $o --target-org target --json | jq -r '[.result.fields[] | select(.type!="address" and .type!="location" and .type!="base64") | .name] | join(", ")'); echo "ROWS $o $(q "SELECT $F FROM $o LIMIT 40" | jq -c '[.[]? | with_entries(select(.value != null and .value != false and (.key|test("Date|ById|SystemModstamp|IsDeleted|OwnerId")|not)))]' 2>/dev/null | head -c 3000)"; done
echo "BPLANS $(q "SELECT Name, Status, SourceRecordId, CreatedDate FROM FulfillmentPlan WHERE UsageType = 'Billing' ORDER BY CreatedDate DESC LIMIT 5")"
echo "BSTEPS $(q "SELECT Name, Status, StepType FROM FulfillmentStep WHERE FulfillmentPlan.UsageType = 'Billing' ORDER BY CreatedDate DESC LIMIT 12")"
echo "TEMPLATES $(q "SELECT Name, FolderName, UiType, IsActive, CreatedDate FROM EmailTemplate WHERE UiType = 'SFX' ORDER BY CreatedDate DESC LIMIT 15")"
echo "PERMSETS $(q "SELECT PermissionSet.Name, COUNT(Id) c FROM PermissionSetAssignment WHERE PermissionSet.IsOwnedByProfile = false GROUP BY PermissionSet.Name ORDER BY PermissionSet.Name")"
echo "FLOWS $(q "SELECT ApiName, IsActive, ProcessType FROM FlowDefinitionView WHERE ApiName LIKE '%unning%' OR ApiName LIKE '%Collection%' OR ApiName LIKE '%Orchestrat%' OR ApiName LIKE '%WriteOff%' OR ApiName LIKE '%Late%'")"
echo "CPSTATUS $(q "SELECT Status, OverdueRiskIndicator, IsClosed, COUNT(Id) c FROM CollectionPlan GROUP BY Status, OverdueRiskIndicator, IsClosed")"
echo "PAYLINKS $(q "SELECT COUNT(Id) c FROM PaymentLink")"
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p; sf project retrieve start --metadata "BillingSettings" "RevenueManagementSettings" "OrderManagementSettings" --target-org target --json > r.json 2>&1; echo "RETR $(jq -c '[.result.files[]? | .fullName]' r.json)"
for f in $(find . -name "*.settings-meta.xml"); do echo "SET $(basename $f): $(tr -d '\n' < $f | sed 's/> *</></g' | head -c 1500)"; done
