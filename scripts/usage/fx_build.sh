#!/usr/bin/env bash
# CHANGES the org: quote exchange-rate pricing (USD price book x Quote Exchange Rate).
#   1 deploy deploy/fx-quote (fields, MB Quote FX Rate flow, permission set)  2 assign the permission set to active users
#   3 point non-USD price books to "North America & Asia (USD)"  4 context attributes  5 pricing procedure steps (active version, in place) + sync
set -uo pipefail
R=$(pwd); API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json | jq -c '[.result.records[]? | del(.attributes)]'; }
echo "== 1 deploy fields/flow/perm set"
sf project deploy start --source-dir deploy/fx-quote --target-org target --wait 30 --json > d1.json 2>&1
jq -c '{status: .result.status, errors: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(. != null) | "\(.fullName): \(.problem)"]}' d1.json
echo "== 2 permission set"
PS=$(q "SELECT Id FROM PermissionSet WHERE Name = 'MB_FX_Pricing'" | jq -r '.[0].Id'); n=0
for u in $(q "SELECT Id FROM User WHERE IsActive = true AND UserType = 'Standard' AND Id NOT IN (SELECT AssigneeId FROM PermissionSetAssignment WHERE PermissionSetId = '$PS')" | jq -r '.[].Id'); do
  sf data create record -s PermissionSetAssignment -v "AssigneeId=$u PermissionSetId=$PS" --target-org target --json | jq -e .result.id >/dev/null && n=$((n+1)); done; echo "assigned to $n users"
echo "== 3 price book sources"
USD=$(q "SELECT Id FROM Pricebook2 WHERE Name = 'North America & Asia (USD)'" | jq -r '.[0].Id')
for pb in $(q "SELECT Id FROM Pricebook2 WHERE Id != '$USD' AND IsActive = true" | jq -r '.[].Id'); do sf data update record -s Pricebook2 -i $pb -v "MB_FX_Source_Pricebook__c=$USD" --target-org target --json | jq -c '{status, message}' | tr -d '\n'; done; echo
echo "$(q "SELECT Name, MB_FX_Source_Pricebook__r.Name FROM Pricebook2 WHERE IsActive = true")"
echo "== 4 context"
T=$(mktemp -d); cd $T; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "ContextDefinition:RLM_SalesTransactionContext" --target-org target >/dev/null 2>&1
f=$(find . -name "RLM_SalesTransactionContext*.xml" | head -1); python3 "$R/scripts/usage/py/fx_ctx_patch.py" "$f" || exit 1
sf project deploy start --source-dir force-app/main/default/contextDefinitions --target-org target --wait 30 --json > r.json 2>&1
jq -c '{status: .result.status, errors: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(. != null) | .problem]}' r.json
echo "== 5 pricing procedure"
sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target --json >/dev/null 2>&1
F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1)
mkdir -p d/expressionSetDefinition; python3 "$R/scripts/usage/py/fx_pp_patch.py" "$F" d/expressionSetDefinition/RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml || exit 1
VER=$(grep -o 'PATCHED active version [0-9]*' /dev/null; python3 -c "import re;x=open('$F').read();print([re.search(r'<versionNumber>(\d+)',v).group(1) for v in re.findall(r'<versions>.*?</versions>',x,re.S) if '<status>Active</status>' in v][0])")
VID=$(q "SELECT Id FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' AND VersionNumber = $VER" | jq -r '.[0].Id')
echo "deactivate v$VER: $(sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=false' --target-org target --json | jq -c '{status, message}')"
sf project deploy start --source-dir d --target-org target --wait 30 --json > p.json 2>&1
jq -c '{status: .result.status, errors: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(. != null) | .problem]}' p.json
cd "$R"; ./scripts/usage/activate_version.sh $VER
