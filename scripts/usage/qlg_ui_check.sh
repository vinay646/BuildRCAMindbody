#!/usr/bin/env bash
# READ ONLY: what Add Locations created on recent quotes, lines per group, and grouping settings
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "GROUPS $(q "SELECT Quote.QuoteNumber, QuoteId, Name, Location_Account__r.Name, CreatedBy.Name, CreatedDate FROM QuoteLineGroup WHERE CreatedDate = LAST_N_DAYS:5 ORDER BY CreatedDate DESC LIMIT 20")"
for Q in $(q "SELECT QuoteId FROM QuoteLineGroup WHERE CreatedDate = LAST_N_DAYS:5 AND CreatedBy.Name != 'Automated Process' ORDER BY CreatedDate DESC LIMIT 6" | jq -r '[.[].QuoteId] | unique | .[]'); do
  echo "QUOTE $Q LINES $(q "SELECT Product2.ProductCode, QuoteLineGroup.Name, Location_Account__r.Name, CreatedDate FROM QuoteLineItem WHERE QuoteId='$Q' ORDER BY CreatedDate")"
done
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "RevenueManagementSettings" --metadata "QuoteSettings" --metadata "IndustriesRevenueSettings" --target-org target >/dev/null 2>&1
for f in $(find . -name "*.settings-meta.xml"); do echo "== $f"; grep -i -E "group|lineEditor|TLE" "$f" | head -20; done
