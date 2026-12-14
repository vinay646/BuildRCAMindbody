#!/usr/bin/env bash
# READ ONLY: active record-triggered flows on Opportunity / Order / OrderItemGroup / QuoteLineGroup in QA
sf data query --use-tooling-api --query "SELECT Definition.DeveloperName, MasterLabel, ProcessType, Status, LastModifiedDate, LastModifiedBy.Name FROM Flow WHERE Status = 'Active' AND ProcessType = 'AutoLaunchedFlow'" --target-org target --json 2>/dev/null | jq -r '.result.records[] | "\(.Definition.DeveloperName) | \(.LastModifiedBy.Name) | \(.LastModifiedDate[0:10])"' | grep -i -E "opp|order|won|close|group|payer|bill" | sed 's/^/FLOW /'
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
for n in $(sf data query --use-tooling-api --query "SELECT Definition.DeveloperName FROM Flow WHERE Status = 'Active' AND ProcessType = 'AutoLaunchedFlow'" --target-org target --json 2>/dev/null | jq -r '.result.records[].Definition.DeveloperName' | grep -i -E "opp|order|won|close"); do
  sf project retrieve start --metadata "Flow:$n" --target-org target >/dev/null 2>&1
  f=$(find . -name "$n.flow-meta.xml"); obj=$(grep -o "<object>[^<]*" $f | head -1); trig=$(grep -o "<recordTriggerType>[^<]*\|<triggerType>[^<]*" $f | tr '\n' ' ')
  acts=$(grep -o "<actionName>[^<]*" $f | sort -u | tr '\n' ' '); filt=$(sed -n '/<start>/,/<\/start>/p' $f | grep -o "<field>[^<]*\|<stringValue>[^<]*" | tr '\n' ' ')
  echo "DETAIL $n | $obj | $trig | $filt | $acts"
done
