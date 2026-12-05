#!/usr/bin/env bash
# Read-only: location count gaps – quotes vs their opportunity, account field, recent examples
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "ACCF $(sf sobject describe --sobject Account --target-org target --json | jq -c '[.result.fields[] | select(.name|test("(?i)location")) | .name]')"
echo "QMISMATCH $(q "SELECT QuoteNumber, Status, IsSyncing, Location_count__c, Opportunity.Location_count__c, Account.Name, CreatedDate FROM Quote WHERE Opportunity.Location_count__c > 0 AND (Location_count__c = null OR Location_count__c = 0) AND Status IN ('Draft','In Review','Approved','Presented') ORDER BY CreatedDate DESC LIMIT 8")"
echo "QMISCOUNT $(q "SELECT COUNT(Id) c FROM Quote WHERE Opportunity.Location_count__c > 0 AND (Location_count__c = null OR Location_count__c = 0) AND Status IN ('Draft','In Review','Approved','Presented')")"
echo "QOK $(q "SELECT COUNT(Id) c FROM Quote WHERE Opportunity.Location_count__c > 0 AND Location_count__c > 0 AND Status IN ('Draft','In Review','Approved','Presented')")"
echo "NIKE $(q "SELECT Name, Location_count__c FROM Account WHERE Name LIKE 'Nike%Corporate%' LIMIT 3" 2>&1)"
echo "OPPNIKE $(q "SELECT Name, Location_count__c, StageName FROM Opportunity WHERE Account.Name LIKE 'Nike%' AND IsClosed = false ORDER BY CreatedDate DESC LIMIT 3")"
