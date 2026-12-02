#!/usr/bin/env bash
# updates the QA TEST LOC opportunity 006i80000035LzlAAE count to 11 and shows the quotes
sf data update record -s Opportunity -i 006i80000035LzlAAE -v "Location_count__c=11" --target-org target 2>&1 | tail -4
sleep 8
sf data query -q "SELECT QuoteNumber, IsSyncing, LineItemCount, Location_count__c, Opportunity.Location_count__c FROM Quote WHERE OpportunityId = '006i80000035LzlAAE'" --target-org target 2>&1 | tail -5
