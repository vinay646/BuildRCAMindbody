#!/usr/bin/env bash
# READ ONLY: orders and flow errors for test opportunity 006i8000003UMqzAAG
OPP=006i8000003UMqzAAG; QUOTE=0Q0i8000000COL7CAO
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "OPP $(q "SELECT StageName, SyncedQuoteId, Created_Order__r.OrderNumber, Order_Creation_Status__c, Order_Creation_Error__c, LastModifiedDate FROM Opportunity WHERE Id='$OPP'")"
echo "ORDERS $(q "SELECT OrderNumber, Status, Account.Name, Billing_Account__r.Name, BillToContact.Name, ShippingStreet, EffectiveDate, CreatedDate, (SELECT Name FROM OrderItemGroups) FROM Order WHERE QuoteId='$QUOTE' ORDER BY OrderNumber")"
echo "TASKS $(q "SELECT Subject, Description, CreatedDate FROM Task WHERE WhatId='$OPP'")"
echo "RTEL $(q "SELECT ErrorMessage, ConfiguratorErrorMessage, CreatedDate FROM RevenueTransactionErrorLog WHERE PrimaryRecordId='$QUOTE'")"
echo "TRACKERS $(q "SELECT Id, Status, Operation, Error, CreatedDate FROM AsyncOperationTracker WHERE CreatedDate = TODAY ORDER BY CreatedDate DESC LIMIT 3" 2>/dev/null)"
echo "INTERVIEWS $(q "SELECT InterviewLabel, InterviewStatus, Error, CreatedDate FROM FlowInterviewLog WHERE FlowDeveloperName='Create_Order_on_Closed_Won' AND CreatedDate = TODAY ORDER BY CreatedDate DESC LIMIT 3" 2>/dev/null)"
