#!/usr/bin/env bash
# Read-only: find the "Only one Bundle is allowed per Quote" rule
echo "VR QLI $(sf data query --use-tooling-api --query "SELECT ValidationName, Active, ErrorMessage, LastModifiedDate, LastModifiedBy.Name FROM ValidationRule WHERE EntityDefinition.QualifiedApiName IN ('QuoteLineItem','Quote')" --target-org target --json 2>&1 | jq -c '[.result.records[]? | [.ValidationName, .Active, (.ErrorMessage|.[0:90]), .LastModifiedDate[0:10], .LastModifiedBy.Name]] // .message')"
echo "QLI FLOWS $(sf data query --query "SELECT ApiName, Label, TriggerType, IsActive, LastModifiedDate, LastModifiedBy FROM FlowDefinitionView WHERE TriggerObjectOrEventLabel = 'Quote Line Item' AND IsActive = true" --target-org target --json 2>&1 | jq -c '[.result.records[]? | [.ApiName, .TriggerType, .LastModifiedDate[0:10], .LastModifiedBy]] // .message')"
W=$(mktemp -d); cd $W; sf project generate --name r >/dev/null 2>&1; cd r
for f in $(sf data query --query "SELECT ApiName FROM FlowDefinitionView WHERE TriggerObjectOrEventLabel = 'Quote Line Item' AND IsActive = true" --target-org target --json 2>/dev/null | jq -r '.result.records[].ApiName'); do sf project retrieve start --metadata "Flow:$f" --target-org target >/dev/null 2>&1; done
echo "MATCH $(grep -l "Only one Bundle" -r force-app 2>/dev/null | xargs -r -n1 basename)"
for f in $(grep -l "Only one Bundle" -r force-app 2>/dev/null); do echo "=====FILE $(basename $f)"; gzip -c "$f" | base64 -w0; echo; done
