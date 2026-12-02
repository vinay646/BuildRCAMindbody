#!/usr/bin/env bash
# Read-only: price books of the failing renewal quote lines, their quote and the linked opportunity
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end) else .message end'; }
echo "LINES $(q "SELECT Id, Quote.QuoteNumber, Quote.OriginalActionType, Quote.Pricebook2.Name, Quote.Opportunity.Name, Quote.Opportunity.Pricebook2.Name, PricebookEntry.Pricebook2.Name, Product2.ProductCode FROM QuoteLineItem WHERE Id IN ('0QLi8000000CJa1GAG','0QLi8000000CJZxGAO')")"
QID=$(q "SELECT QuoteId FROM QuoteLineItem WHERE Id = '0QLi8000000CJa1GAG'" | jq -r '.[0].QuoteId')
echo "QUOTE $(q "SELECT QuoteNumber, OpportunityId, Pricebook2Id, Opportunity.Pricebook2Id, IsSyncing, Opportunity.SyncedQuoteId, CreatedBy.Name, CreatedDate FROM Quote WHERE Id = '$QID'")"
