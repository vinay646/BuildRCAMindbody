#!/usr/bin/env bash
# read-only except a direct update of the test quote 00000502 (QA TEST LOC)
Q=$(sf data query -q "SELECT Id FROM Quote WHERE QuoteNumber='00000502'" --target-org target --json | python3 -c 'import json,sys;print(json.load(sys.stdin)["result"]["records"][0]["Id"])')
sf data update record -s Quote -i $Q -v "Location_count__c=11" --target-org target 2>&1 | tail -3
sf data query -q "SELECT Id, IsSyncing, Location_count__c, Opportunity.Location_count__c, Opportunity.Account.Region__c FROM Quote WHERE QuoteNumber IN ('00000501','00000502','00000497')" --target-org target 2>&1 | tail -6
sf data query -q "SELECT Id, InterviewLabel, CurrentElement, InterviewStatus, CreatedDate FROM FlowInterview WHERE CreatedDate = TODAY ORDER BY CreatedDate DESC LIMIT 5" --target-org target 2>&1 | tail -7
