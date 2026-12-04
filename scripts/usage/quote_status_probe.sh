#!/usr/bin/env bash
# Read-only: quote status values, flows touching Quote.Status, document templates, Nike quote status
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
qt() { sf data query --use-tooling-api --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]'; }
echo "STATUS $(sf sobject describe --sobject Quote --target-org target --json | jq -c '[.result.fields[]|select(.name=="Status")|.picklistValues[]|{v:.value,a:.active,d:.defaultValue}]')"
echo "QFLOWS $(qt "SELECT ApiName, ProcessType, TriggerType, Label FROM FlowDefinitionView WHERE IsActive = true AND (TriggerObjectOrEventLabel = 'Quote' OR TriggerObjectOrEventLabel = 'Opportunity' OR TriggerObjectOrEventLabel = 'Order' OR ApiName LIKE '%Quote%' OR ApiName LIKE '%Status%' OR ApiName LIKE '%Doc%' OR ApiName LIKE '%Sign%')" 2>/dev/null || q "SELECT ApiName, ProcessType, TriggerType, Label FROM FlowDefinitionView WHERE IsActive = true AND (TriggerObjectOrEventLabel IN ('Quote','Opportunity','Order') OR ApiName LIKE '%Quote%' OR ApiName LIKE '%Doc%' OR ApiName LIKE '%Sign%')")"
echo "DOCTPL $(q "SELECT Name, Type, IsActive, TokenMappingType, UsageType FROM DocumentTemplate LIMIT 20" 2>/dev/null)"
echo "DOCTPL2 $(qt "SELECT DeveloperName, MasterLabel FROM OmniDocumentTemplate LIMIT 0" 2>/dev/null)"
echo "QDOC $(q "SELECT Name, ParentId, CreatedDate FROM QuoteDocument ORDER BY CreatedDate DESC LIMIT 5" 2>/dev/null)"
echo "ESIGN $(q "SELECT Id, Status, CreatedDate FROM DocuSignStatus__c LIMIT 1" 2>/dev/null) $(q "SELECT Name, Status FROM SignatureRequest LIMIT 3" 2>/dev/null)"
echo "NIKE $(q "SELECT QuoteNumber, Status, IsSyncing, Opportunity.StageName, Opportunity.Name FROM Quote WHERE QuoteNumber IN ('00000486','00000135','00000523')")"
echo "BYSTATUS $(q "SELECT Status, COUNT(Id) n FROM Quote GROUP BY Status")"
for f in $(qt "SELECT ApiName FROM FlowDefinitionView WHERE IsActive = true AND (TriggerObjectOrEventLabel IN ('Quote','Opportunity','Order'))" | jq -r '.[].ApiName' 2>/dev/null); do echo "FLOWSTAT $f $(sf data query --use-tooling-api --query "SELECT Metadata FROM Flow WHERE Definition.DeveloperName = '$f' AND Status = 'Active'" --target-org target --json 2>/dev/null | jq -c '[.. | objects | select(.field? == "Status" or .assignToReference? == "$Record.Status") ] | .[:4]')"; done
