#!/usr/bin/env bash
# CHANGES dev pricing: removes the FX steps from the active pricing procedure version, then retries pricing on a USD quote
R=$(pwd); API="/services/data/v$ORG_API"
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target --json >/dev/null 2>&1
F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1)
mkdir -p d/expressionSetDefinition; python3 "$R/scripts/usage/py/fx_pp_revert.py" "$F" d/expressionSetDefinition/RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml || exit 1
VER=$(python3 -c "import re;x=open('$F').read();print([re.search(r'<versionNumber>(\d+)',v).group(1) for v in re.findall(r'<versions>.*?</versions>',x,re.S) if '<status>Active</status>' in v][0])")
VID=$(sf data query -q "SELECT Id FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' AND VersionNumber = $VER" --target-org target --json | jq -r '.result.records[0].Id')
sf data update record --sobject ExpressionSetVersion --record-id $VID --values 'IsActive=false' --target-org target --json | jq -c '{status, message}'
sf project deploy start --source-dir d --target-org target --wait 30 --json | jq -c '{s: .result.status, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}'
cd "$R"; ./scripts/usage/activate_version.sh $VER | tail -2; sleep 15
try() { sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"catalogRatesPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"d\",\"records\":[{\"referenceId\":\"q\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$1\"},\"Description\":\"diag\"}}]}}" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse[0].message}'; }
echo "USD quote after revert: $(try 0Q0hm0000006M97CAE)"
