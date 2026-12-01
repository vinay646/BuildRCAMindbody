#!/usr/bin/env bash
# Read-only: MR-120 build in QA - order flow logic, Opportunity rules, retry action, recent won opportunities and their orders
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end) else .message end'; }
t() { sf data query --use-tooling-api --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end)'; }
echo "OPP FLOWS $(q "SELECT ApiName, TriggerType, IsActive, LastModifiedDate FROM FlowDefinitionView WHERE IsActive = true AND TriggerObjectOrEventLabel IN ('Opportunity','Order')" | jq -c '[.[] | [.ApiName, .TriggerType, .LastModifiedDate[0:10]]]')"
echo "OPP RULES $(t "SELECT ValidationName, Active, ErrorMessage FROM ValidationRule WHERE EntityDefinition.QualifiedApiName = 'Opportunity'" | jq -c '[.[] | [.ValidationName, .Active, .ErrorMessage[0:90]]]')"
echo "OPP BUTTONS $(t "SELECT Name, MasterLabel FROM WebLink WHERE PageOrSobjectType = 'Opportunity'") $(sf sobject describe --sobject Opportunity --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Order|Retry|ARR|MRR|One_Time|Booking";"i")) | [.name,.type]]')"
echo "QUICK ACTIONS $(t "SELECT DeveloperName, Type, SobjectType FROM QuickActionDefinition WHERE SobjectType = 'Opportunity'" | jq -c '[.[] | [.DeveloperName, .Type]]')"
echo "WON OPPS $(q "SELECT Name, StageName, Order_Creation_Status__c, Order_Creation_Error__c, Created_Order__r.OrderNumber, Created_Order__r.Status, ARR__c, MRR__c, One_Time_Value__c, LastModifiedDate FROM Opportunity WHERE StageName = 'Closed Won' AND LastModifiedDate = LAST_N_DAYS:7 ORDER BY LastModifiedDate DESC LIMIT 8" | cut -c1-2500)"
echo "ORDERS PER OPP $(q "SELECT OpportunityId, COUNT(Id) n FROM Order WHERE CreatedDate = LAST_N_DAYS:7 AND OpportunityId != null GROUP BY OpportunityId HAVING COUNT(Id) > 1")"
mkdir -p qfd
for f in Create_Order_on_Closed_Won Prevent_Closed_Won_Without_Approved_Quote; do
  sf project retrieve start --metadata "Flow:$f" --target-org target --output-dir qfd --json > /dev/null 2>&1
  x=$(find qfd -name "$f.flow-meta.xml" | head -1); echo "===== $f"
  [ -n "$x" ] && python3 - "$x" <<'P'
import sys,re
s=open(sys.argv[1]).read()
s=re.sub(r'<locationX>.*?</locationY>','',s,flags=re.S); s=re.sub(r'\s*<processMetadataValues>.*?</processMetadataValues>','',s,flags=re.S)
s=re.sub(r'<(label|interviewLabel|apiVersion|environments|areMetricsLoggedToDataCloud|storeOutputAutomatically|assignNullValuesIfNoRecordsFound|getFirstRecordOnly|isCollection|isInput|isOutput)>[^<]*</\1>','',s)
s=re.sub(r'<value><(elementReference|stringValue|booleanValue|numberValue)>([^<]*)</\1></value>',r'=\2',s)
s=re.sub(r'</?(rules|conditions|filters|inputAssignments|assignmentItems|connector|value|rightValue|Flow|start|inputParameters|outputParameters)[^>]*>',' ',s)
s=re.sub(r'<(\w+)>([^<]*)</\1>',r' \1:\2',s); s=re.sub(r'<\?xml[^>]*>','',s); s=re.sub(r'\s+',' ',s); print(s[:12000])
P
done
