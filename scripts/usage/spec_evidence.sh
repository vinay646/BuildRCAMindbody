#!/usr/bin/env bash
# Read-only: evidence in QA for spec requirements (fields, flows, rules, records)
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .result then [.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR " + (.message|tostring|.[0:120])) end'; }
c() { sf data query --query "SELECT COUNT() FROM $1" --target-org target --json 2>&1 | jq -r 'if .result then .result.totalSize else "ERR" end'; }
cf() { sf api request rest "$API/sobjects/$1/describe" --target-org target 2>/dev/null | jq -c '[.fields[] | select(.custom) | .name]'; }
for o in Account Contract Asset Order OrderItem Quote QuoteLineItem Opportunity Product2 ContactPointAddress BillingAccount QuoteLineGroup; do echo "CF $o $(cf $o)"; done
echo "ASSET STATUS $(sf api request rest "$API/sobjects/Asset/describe" --target-org target 2>/dev/null | jq -c '[.fields[] | select(.name=="Status") | .picklistValues[].value]')"
for o in Promotion AssetStatePeriod AssetAction CreditMemo DebitMemo Payment PaymentMethod CardPaymentMethod PaymentGateway CollectionPlan Invoice InvoiceLine DocumentTemplate QuoteLineGroup TaxEngine TaxTreatment BillingArrangement Contract LegalEntity UsageEntitlementAccount TransactionJournal Report Dashboard Case; do echo "COUNT $o $(c $o)"; done
echo "TAX ENGINES $(q "SELECT TaxEngineName, Status FROM TaxEngine")"
echo "LEGAL ENTITIES $(q "SELECT Name, Status FROM LegalEntity")"
echo "DOC TEMPLATES $(q "SELECT Name, Type, IsActive FROM DocumentTemplate")"
echo "PACKAGES $(sf data query --use-tooling-api --query "SELECT SubscriberPackage.Name, SubscriberPackage.NamespacePrefix FROM InstalledSubscriberPackage" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | .SubscriberPackage.Name]')"
echo "VR $(sf data query --use-tooling-api --query "SELECT EntityDefinition.QualifiedApiName, ValidationName, Active FROM ValidationRule WHERE Active = true" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | "\(.EntityDefinition.QualifiedApiName).\(.ValidationName)"]')"
echo "FLOWS $(q "SELECT ApiName, ProcessType, TriggerType FROM FlowDefinitionView WHERE IsActive = true AND NamespacePrefix = null" | jq -c 'if type=="array" then [.[] | .ApiName] else . end')"
echo "REPORTS $(q "SELECT Name, FolderName FROM Report WHERE NOT FolderName LIKE '%Sample%' ORDER BY LastModifiedDate DESC LIMIT 60" | jq -c 'if type=="array" then [.[] | .Name] else . end')"
echo "DASHBOARDS $(q "SELECT Title FROM Dashboard LIMIT 20" | jq -c 'if type=="array" then [.[] | .Title] else . end')"
echo "PROMOS $(q "SELECT Name, IsActive FROM Promotion LIMIT 10")"
echo "SCHED JOBS $(q "SELECT CronJobDetail.Name, State, NextFireTime FROM CronTrigger WHERE State != 'DELETED' LIMIT 30" | jq -c 'if type=="array" then [.[] | [.CronJobDetail.Name, .State]] else . end')"
echo "APPROVAL $(q "SELECT DeveloperName, Status FROM ApprovalWorkflowDefinition" 2>&1 | head -c 600)"
echo "CONTRACT SAMPLE $(q "SELECT ContractNumber, Status, ContractTerm, StartDate, EndDate FROM Contract ORDER BY CreatedDate DESC LIMIT 3")"
echo "INVOICE STATUS $(q "SELECT Status, COUNT(Id) n FROM Invoice GROUP BY Status")"
echo "PERMSETS $(q "SELECT Name FROM PermissionSet WHERE IsOwnedByProfile = false AND NamespacePrefix = null AND (Name LIKE 'MB%' OR Name LIKE 'Mindbody%')" | jq -c 'if type=="array" then [.[] | .Name] else . end')"
