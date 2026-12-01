#!/usr/bin/env bash
# Read-only: prints the logic of named flows (FLOWS env, space separated)
mkdir -p qfd; cd "${ROOT:-.}"
for f in ${FLOWS:-Sync_Quote_Term_to_Quote_Line_Items Sync_Quote_Line_Item_ARR_MRR_to_Quote}; do
  sf project retrieve start --metadata "Flow:$f" --target-org target --output-dir qfd --json > /dev/null 2>&1
  x=$(find qfd -name "$f.flow-meta.xml" | head -1); echo "===== $f"
  [ -n "$x" ] && python3 - "$x" <<'P'
import sys,re
s=open(sys.argv[1]).read()
s=re.sub(r'<locationX>.*?</locationY>','',s,flags=re.S); s=re.sub(r'\s*<processMetadataValues>.*?</processMetadataValues>','',s,flags=re.S)
s=re.sub(r'<(label|interviewLabel|apiVersion|environments|areMetricsLoggedToDataCloud|storeOutputAutomatically|assignNullValuesIfNoRecordsFound|getFirstRecordOnly|isCollection|isInput|isOutput)>[^<]*</\1>','',s)
s=re.sub(r'<value><(elementReference|stringValue|booleanValue|numberValue)>([^<]*)</\1></value>',r'=\2',s)
s=re.sub(r'</?(rules|conditions|filters|inputAssignments|assignmentItems|connector|value|rightValue|Flow|start)[^>]*>',' ',s)
s=re.sub(r'<(\w+)>([^<]*)</\1>',r' \1:\2',s); s=re.sub(r'<\?xml[^>]*>','',s); s=re.sub(r'\s+',' ',s); print(s[:3500])
P
done
