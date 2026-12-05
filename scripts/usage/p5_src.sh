#!/usr/bin/env bash
# Read-only: which object has key prefix 1Eu, its fields, and the record behind a Billing orchestration plan
API="/services/data/v$ORG_API"
O=$(sf api request rest "$API/sobjects" --target-org target 2>&1 | jq -r '.sobjects[] | select(.keyPrefix=="1Eu") | .name'); echo "OBJ $O"
[ -n "$O" ] && echo "FIELDS $(sf sobject describe --sobject $O --target-org target --json | jq -c '[.result.fields[] | {n:.name, t:.type, r:(.referenceTo|join(","))}]' | head -c 2500)"
[ -n "$O" ] && echo "REC $(sf api request rest "$API/sobjects/$O/1Eui80000000ldFCAQ" --target-org target 2>&1 | jq -c 'del(.attributes)' | head -c 1500)"
echo "CP_PREFIX $(sf api request rest "$API/sobjects" --target-org target 2>&1 | jq -r '.sobjects[] | select(.name=="CollectionPlan") | .keyPrefix')"
