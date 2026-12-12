#!/usr/bin/env bash
# Read-only: retrieve flows to change for location groups; print them
W=$(mktemp -d); cd $W; sf project generate --name r >/dev/null 2>&1; cd r
for f in MB_Quote_Line_One_Plan_No_Duplicates Asset_Creation_Location_count_update_on_root_account; do
  sf project retrieve start --metadata "Flow:$f" --target-org target >/dev/null 2>&1
done
for f in $(find force-app -name '*.flow-meta.xml'); do echo "=====FILE $(basename $f)"; gzip -c "$f" | base64 -w0; echo; done
