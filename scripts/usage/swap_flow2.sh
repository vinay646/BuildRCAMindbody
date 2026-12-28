#!/usr/bin/env bash
# READ ONLY
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .status==0 then [.result.records[] | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else ("ERR: " + .message) end'; }
echo "VERS $(sf data query --use-tooling-api --query "SELECT VersionNumber, Status, CreatedBy.Name, CreatedDate, LastModifiedBy.Name, LastModifiedDate, Description FROM Flow WHERE Definition.DeveloperName='MB_Quote_Line_Default_Dates'" --target-org target --json | jq -c '[.result.records[] | {v:.VersionNumber, s:.Status, cby:.CreatedBy.Name, c:.CreatedDate[0:16], by:.LastModifiedBy.Name, d:.LastModifiedDate[0:16], desc:.Description}]')"
echo "Q $(q "SELECT QuoteNumber, StartDate, RLM_TermMonths__c, OriginalActionType FROM Quote WHERE QuoteNumber IN ('00001177','00001158')")"
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "Flow:MB_Quote_Line_Default_Dates" --target-org target >/dev/null 2>&1
f=$(find . -name "MB_Quote_Line_Default_Dates.flow-meta.xml"); echo "=====XML"; sed -E 's/<location[XY]>[0-9]+<\/location[XY]>//' $f | grep -v '^\s*$'; echo "=====END"
