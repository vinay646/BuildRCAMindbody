#!/usr/bin/env bash
# Read-only: summary of flows that may overwrite quote line prices
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
sf project retrieve start --metadata "Flow:Auto_Update_QLE_Price_based_on_Quote_Billing_Frequency" "Flow:MB_Quote_Line_Floor_Price" --target-org target --json >/dev/null 2>&1
for f in $(find . -name "*.flow-meta.xml"); do echo "FLOW $f"; tr -d '\n' < $f | sed 's/>\s*</></g' | grep -o '<recordUpdates>.\{0,900\}\|<start>.\{0,700\}\|<recordLookups>.\{0,500\}\|<description>[^<]*\|<lastModifiedBy>[^<]*' | sed 's/^/  /' | head -20; done
sf data query -q "SELECT ApiName, LastModifiedDate, LastModifiedBy.Name, IsActive FROM FlowDefinitionView WHERE ApiName IN ('Auto_Update_QLE_Price_based_on_Quote_Billing_Frequency','MB_Quote_Line_Floor_Price')" --target-org target --json | jq -c '[.result.records[] | del(.attributes) | .LastModifiedBy |= .Name?]' | sed 's/^/FDV /'
