#!/usr/bin/env bash
# Read-only: usage rating state in QA; accounts starting with Z; journals, summaries, ratable summaries, failed job records
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
echo "Z ACCOUNTS $(q "SELECT Id, Name, CurrencyIsoCode, MB_Region__c, CreatedDate FROM Account WHERE Name LIKE 'Z%' OR Name LIKE '% Z %' OR Name LIKE '%Zen%' ORDER BY CreatedDate DESC LIMIT 15")"
echo "UEA $(q "SELECT Id, Name, Account.Name, GrantBindingTargetId, BillingPeriodStartDateTime, BillingPeriodEndDateTime, CreatedDate FROM UsageEntitlementAccount ORDER BY CreatedDate DESC")"
echo "ARCE $(q "SELECT Name, AssetId, Asset.Name, Asset.Account.Name, RateCardEntryId, CreatedDate FROM AssetRateCardEntry ORDER BY CreatedDate DESC")"
echo "TJ $(q "SELECT Name, Account.Name, Status, UsageType, Quantity, UsageResource.Code, ReferenceRecord.Name, CreatedDate FROM TransactionJournal WHERE UsageType='UsageManagement' ORDER BY CreatedDate DESC LIMIT 20")"
echo "SUMMARIES $(q "SELECT Name, Asset.Name, Asset.Account.Name, Status, ConsumptionUnits, StartDateTime, EndDateTime FROM UsageSummary ORDER BY CreatedDate DESC LIMIT 15")"
echo "RATABLE $(q "SELECT FIELDS(STANDARD) FROM UsageRatableSummary ORDER BY CreatedDate DESC LIMIT 10" | jq -c '[.[] | with_entries(select(.value != null and (.key|test("LastModified|System|IsDeleted|CreatedById|OwnerId")|not)))]')"
echo "BPI $(q "SELECT FIELDS(STANDARD) FROM UsageBillingPeriodItem ORDER BY CreatedDate DESC LIMIT 10" | jq -c '[.[] | with_entries(select(.value != null and (.key|test("LastModified|System|IsDeleted|CreatedById|OwnerId")|not)))]')"
echo "JOB PARTS 3D $(q "SELECT CreatedDate, BatchJobId, Name, Status, InputRecordCount, OutputRecordCount, FailedRecordCount FROM BatchJobPart WHERE CreatedDate = LAST_N_DAYS:3 AND (FailedRecordCount > 0 OR Status = 'Failed') ORDER BY CreatedDate DESC LIMIT 20" | jq -c '[.[] | [.CreatedDate[0:19], .BatchJobId, .Name, .Status, .InputRecordCount, .OutputRecordCount, .FailedRecordCount]]')"
echo "FAILED RECS $(q "SELECT CreatedDate, BatchJobPart.Name, Record, ErrorDescription FROM BatchJobPartFailedRecord WHERE CreatedDate = LAST_N_DAYS:3 ORDER BY CreatedDate DESC LIMIT 15" | jq -c '[.[] | [.CreatedDate[0:19], .BatchJobPart.Name, .Record, .ErrorDescription]]')"
echo "DPE DEFS $(q "SELECT DeveloperName, MasterLabel FROM BatchCalcJobDefinition WHERE DeveloperName LIKE '%Usage%' OR DeveloperName LIKE '%Rat%' OR DeveloperName LIKE '%Liable%'")"
