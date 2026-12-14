#!/usr/bin/env bash
# READ ONLY: why orders 00000383/384 stayed Draft - tasks, errors, which flow activates orders in QA, and older Closed Won orders' status
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "ORDERS $(q "SELECT OrderNumber, Status, CreatedDate, LastModifiedDate, LastModifiedBy.Name FROM Order WHERE OrderNumber IN ('00000383','00000384')")"
echo "TASKS $(q "SELECT What.Name, Subject, Description, CreatedDate FROM Task WHERE CreatedDate = TODAY AND (Subject LIKE '%Order%' OR Subject LIKE '%Activation%') ORDER BY CreatedDate DESC LIMIT 6")"
echo "RECENT WON ORDERS $(q "SELECT OrderNumber, Status, Account.Name, CreatedBy.Name, CreatedDate, ActivatedDate, ActivatedBy.Name FROM Order WHERE CreatedDate = LAST_N_DAYS:7 AND CreatedBy.Name != 'Vinay Prudhvi' ORDER BY CreatedDate DESC LIMIT 8")"
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
for n in $(sf data query --use-tooling-api --query "SELECT Definition.DeveloperName FROM Flow WHERE Status = 'Active'" --target-org target --json 2>/dev/null | jq -r '.result.records[].Definition.DeveloperName'); do echo $n; done > all.txt
grep -i -E "activ" all.txt | sed 's/^/ACTFLOW /'
for n in $(grep -i -E "activ" all.txt); do sf project retrieve start --metadata "Flow:$n" --target-org target >/dev/null 2>&1; f=$(find . -name "$n.flow-meta.xml"); echo "DETAIL $n | $(sed -n '/<start>/,/<\/start>/p' $f | grep -o "<object>[^<]*\|<recordTriggerType>[^<]*\|<triggerType>[^<]*\|<pathType>[^<]*\|<field>[^<]*\|<stringValue>[^<]*" | tr '\n' ' ') | $(grep -o "<description>[^<]*" $f | head -1 | cut -c1-300)"; done
