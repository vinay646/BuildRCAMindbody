#!/usr/bin/env bash
# READ ONLY: Closed Won flow versions now, and state of test opportunity 006i8000003UZjNAAW
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "VERSIONS $(sf data query --use-tooling-api --query "SELECT VersionNumber, Status, LastModifiedDate, LastModifiedBy.Name FROM Flow WHERE Definition.DeveloperName = 'Create_Order_on_Closed_Won' ORDER BY VersionNumber DESC LIMIT 4" --target-org target --json | jq -c '[.result.records[] | {v: .VersionNumber, s: .Status, d: .LastModifiedDate, by: .LastModifiedBy.Name}]')"
echo "WONFLOWS $(sf data query --use-tooling-api --query "SELECT Definition.DeveloperName, VersionNumber, LastModifiedDate, LastModifiedBy.Name FROM Flow WHERE Status = 'Active' AND LastModifiedDate = TODAY" --target-org target --json | jq -c '[.result.records[] | {n: .Definition.DeveloperName, v: .VersionNumber, d: .LastModifiedDate, by: .LastModifiedBy.Name}]')"
echo "OPP $(q "SELECT StageName, SyncedQuoteId, Created_Order__r.OrderNumber, Order_Creation_Status__c, Order_Creation_Error__c FROM Opportunity WHERE Id='006i8000003UZjNAAW'")"
echo "QUOTE $(q "SELECT Status, StartDate, CalculationStatus FROM Quote WHERE Id='0Q0i8000000CQd3CAG'")"
echo "ORDERS $(q "SELECT OrderNumber, Status, CreatedDate FROM Order WHERE QuoteId='0Q0i8000000CQd3CAG'")"
echo "RTEL $(q "SELECT ErrorMessage, ConfiguratorErrorMessage, CreatedDate FROM RevenueTransactionErrorLog WHERE PrimaryRecordId='0Q0i8000000CQd3CAG'")"
