#!/usr/bin/env bash
# Read-only: retrieve Quote action, layouts and record page; print them gzipped
W=$(mktemp -d); cd $W; sf project generate --name r >/dev/null 2>&1; cd r
sf project retrieve start --metadata "QuickAction:Quote.RLM_Create_Ramp_Schedule_V4" --metadata "Layout:Quote-RLM Quote Layout" --metadata "Layout:Quote-Quote Layout" --metadata "FlexiPage:RLM_Quote_Record_Page" --target-org target >/dev/null 2>&1
for f in $(find force-app -type f -name '*-meta.xml' | tr ' ' '?'); do f=$(echo "$f" | tr '?' ' '); echo "=====FILE $(basename "$f" | tr ' ' '_')"; gzip -c "$f" | base64 -w0; echo; done
