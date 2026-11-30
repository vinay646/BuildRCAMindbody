#!/usr/bin/env bash
# Read-only: MR-118 / MR-119 build in QA (flows, rules, status values, matching fields)
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[]? | del(.attributes)] else .message end'; }
t() { sf data query --use-tooling-api --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)] | walk(if type=="object" then del(.attributes) else . end)'; }
echo "QUOTE STATUS $(sf sobject describe --sobject Quote --target-org target --json | jq -c '[.result.fields[] | select(.name=="Status") | .picklistValues[] | select(.active) | .value]')"
echo "VR $(t "SELECT EntityDefinition.QualifiedApiName, ValidationName, Active, ErrorMessage FROM ValidationRule WHERE EntityDefinition.QualifiedApiName IN ('Quote','Opportunity','OpportunityLineItem','QuoteLineItem')")"
for o in Opportunity Quote OpportunityLineItem QuoteLineItem; do echo "$o CUSTOM $(sf sobject describe --sobject $o --target-org target --json | jq -c '[.result.fields[] | select(.custom) | .name]')"; done
mkdir -p qa-flows
for f in $(sf data query --query "SELECT ApiName FROM FlowDefinitionView WHERE IsActive = true AND (ApiName LIKE '%ync%' OR ApiName LIKE '%Closed_Won%' OR ApiName LIKE '%Finalize%' OR ApiName LIKE '%Quote%Status%' OR ApiName LIKE '%Opportunity_Product%')" --target-org target --json | jq -r '.result.records[].ApiName'); do
  sf project retrieve start --metadata "Flow:$f" --target-org target --output-dir qa-flows --json > /dev/null 2>&1
  x=$(find qa-flows -name "$f.flow-meta.xml" | head -1); echo "===== $f"
  [ -n "$x" ] && python3 - "$x" <<'P'
import sys,re
s=open(sys.argv[1]).read()
s=re.sub(r'<locationX>.*?</locationY>','',s,flags=re.S); s=re.sub(r'\s*<processMetadataValues>.*?</processMetadataValues>','',s,flags=re.S)
s=re.sub(r'<(label|interviewLabel|apiVersion|environments|areMetricsLoggedToDataCloud|storeOutputAutomatically|assignNullValuesIfNoRecordsFound|getFirstRecordOnly|isCollection|isInput|isOutput|locationX|locationY)>[^<]*</\1>','',s)
s=re.sub(r'<value><(elementReference|stringValue|booleanValue|numberValue)>([^<]*)</\1></value>',r'=\2',s)
s=re.sub(r'</?(rules|conditions|filters|inputAssignments|assignmentItems|connector|value|rightValue|Flow|start)[^>]*>',' ',s)
s=re.sub(r'<(\w+)>([^<]*)</\1>',r' \1:\2',s); s=re.sub(r'<\?xml[^>]*>','',s)
s=re.sub(r'\s+',' ',s); print(s[:2500])
P
done
