#!/usr/bin/env bash
# Read-only: retrieves the record pages and layouts for Account, Contact, Opportunity, Quote from the org; prints them as base64 tar
t() { sf data query --use-tooling-api --query "$1" --target-org target --json 2>/dev/null | jq -r '.result.records[]? | .x'; }
FP=$(sf data query --use-tooling-api --query "SELECT DeveloperName, EntityDefinitionId FROM FlexiPage WHERE EntityDefinitionId IN ('Account','Contact','Opportunity','Quote') AND Type = 'RecordPage'" --target-org target --json | jq -r '.result.records[] | "FlexiPage:\(.DeveloperName)"')
LY=$(sf data query --use-tooling-api --query "SELECT Name, TableEnumOrId FROM Layout WHERE TableEnumOrId IN ('Account','Contact','Opportunity','Quote')" --target-org target --json | jq -r '.result.records[] | "Layout:\(.TableEnumOrId)-\(.Name)"')
echo "PAGES $FP" | tr '\n' ' '; echo; echo "LAYOUTS $LY" | tr '\n' ' '; echo
args=(); while IFS= read -r m; do [ -n "$m" ] && args+=(--metadata "$m"); done <<< "$FP"$'\n'"$LY"
mkdir -p uiret; sf project retrieve start "${args[@]}" --target-org target --target-metadata-dir uiret --unzip --wait 20 --json > uiret.json 2>&1 || true
jq -r '.result.messages // [] | .[] | "WARN \(.fileName // ""): \(.problem)"' uiret.json 2>/dev/null | head
find uiret -type f ! -name '*.zip' | sed 's/^/FILE /'
echo "BEGIN_TGZ"; tar czf - -C uiret . | base64 -w 0; echo; echo "END_TGZ"
