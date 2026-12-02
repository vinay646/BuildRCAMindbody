#!/usr/bin/env bash
# Read-only: compare the Accelerate and Ultimate Pick-a-Spot bundle components field by field
F=$(sf sobject describe --sobject ProductRelatedComponent --target-org target --json | jq -r '[.result.fields[] | select(.type!="address" and .type!="location") | .name] | join(",")')
sf data query --query "SELECT $F FROM ProductRelatedComponent WHERE Id IN ('0dSi80000001JK1EAM','0dSi80000001JLeEAM')" --target-org target --json | jq -c '.result.records[] | del(.attributes)' | python3 -c "
import sys,json
a,b=[json.loads(l) for l in sys.stdin]
for k in a:
    if a[k]!=b[k] and k not in ('Id','Name','CreatedDate','LastModifiedDate','SystemModstamp','LastViewedDate','LastReferencedDate'): print('DIFF',k,'ACC=',a[k],'ULT=',b[k])"
