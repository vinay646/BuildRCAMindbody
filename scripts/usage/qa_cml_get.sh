#!/usr/bin/env bash
# Read-only: retrieves the Mindbody Plans constraint model definition and prints it (base64 tar)
mkdir -p cm; sf project retrieve start --metadata "ExpressionSetDefinition:Mindbody_Plans" --target-org target --target-metadata-dir cm --unzip --wait 10 --json > cm.json 2>&1
jq -r '.result.messages // [] | .[] | "WARN \(.problem)"' cm.json 2>/dev/null | head -3
find cm -type f | sed 's/^/FILE /'
echo "BEGIN_CM"; tar czf - -C cm . | base64 -w 0; echo; echo "END_CM"
