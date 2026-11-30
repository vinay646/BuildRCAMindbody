#!/usr/bin/env bash
# Read-only: QA approval build - flows, formula fields, groups, recent approval runs
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end) else .message end'; }
ALL=$(sf data query --query "SELECT ApiName, ProcessType, TriggerObjectOrEventLabel, LastModifiedDate FROM FlowDefinitionView WHERE IsActive = true" --target-org target --json | jq -c '[.result.records[] | select((.ApiName|test("pprov";"i")) or (.ProcessType|test("Approv|Orchestr";"i"))) | [.ApiName, .ProcessType, .TriggerObjectOrEventLabel, .LastModifiedDate[0:10]]]')
echo "FLOWS $ALL"
echo "ORCH OF LAST SUBMISSIONS $(q "SELECT Status, RelatedRecordId, FlowOrchestrationInstance.FlowOrchestration.DeveloperName, CreatedDate FROM ApprovalSubmission ORDER BY CreatedDate DESC LIMIT 4")"
# $(sf sobject describe --sobject ApprovalSubmission --target-org target --json | jq -c '[.result.fields[].name]')"
for o in Quote QuoteLineItem; do
  echo "$o FIELDS $(sf sobject describe --sobject $o --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Approv|MB_|Floor|Discount|Limit|Enterprise|Combined";"i")) | select(.custom) | [.name, .type, (.calculatedFormula // "" | gsub("\\s+";" ") | .[0:260])]]')"
done
echo "GROUPS $(q "SELECT Name, DeveloperName, Type FROM Group WHERE Type IN ('Regular','Queue') AND (Name LIKE '%MB%' OR Name LIKE '%pprov%' OR Name LIKE '%Deal%' OR Name LIKE '%Finance%' OR Name LIKE '%Sales%' OR Name LIKE '%Manager%' OR Name LIKE '%Director%')")"
echo "MEMBERS $(q "SELECT Group.Name, UserOrGroupId FROM GroupMember WHERE Group.Type IN ('Regular','Queue') AND (Group.Name LIKE '%MB%' OR Group.Name LIKE '%pprov%' OR Group.Name LIKE '%Deal%' OR Group.Name LIKE '%Finance%' OR Group.Name LIKE '%Sales%')" | jq -c '[.[] | .Group.Name] | group_by(.) | map([.[0], length])')"
echo "RUNS $(q "SELECT Name, Status, ApprovalSubmission.RelatedRecordId, CreatedDate FROM ApprovalWorkItem ORDER BY CreatedDate DESC LIMIT 8" )"
echo "SUBMISSIONS $(q "SELECT Id, Status, RelatedRecordId, CreatedDate FROM ApprovalSubmission ORDER BY CreatedDate DESC LIMIT 5")"
mkdir -p qa-flows
for f in $(echo "$ALL" | jq -r '.[][0]'); do
  sf project retrieve start --metadata "Flow:$f" --target-org target --output-dir qa-flows --json > /dev/null 2>&1
  x=$(find qa-flows -name "$f.flow-meta.xml" | head -1); echo "===== $f"
  [ -n "$x" ] && python3 - "$x" <<'P'
import sys,re
s=open(sys.argv[1]).read()
s=re.sub(r'<locationX>.*?</locationY>','',s,flags=re.S); s=re.sub(r'\s*<processMetadataValues>.*?</processMetadataValues>','',s,flags=re.S)
s=re.sub(r'<(label|interviewLabel|apiVersion|environments|areMetricsLoggedToDataCloud|storeOutputAutomatically|assignNullValuesIfNoRecordsFound|getFirstRecordOnly|isCollection|isInput|isOutput|locationX|locationY|isGoTo)>[^<]*</\1>','',s)
s=re.sub(r'<value><(elementReference|stringValue|booleanValue|numberValue)>([^<]*)</\1></value>',r'=\2',s)
s=re.sub(r'</?(rules|conditions|filters|inputAssignments|assignmentItems|connector|value|rightValue|Flow|start|inputParameters|outputParameters)[^>]*>',' ',s)
s=re.sub(r'<(\w+)>([^<]*)</\1>',r' \1:\2',s); s=re.sub(r'<\?xml[^>]*>','',s)
s=re.sub(r'\s+',' ',s); print(s[:9000])
P
done
