#!/usr/bin/env bash
# CHANGES the org: deploys MB Dunning - Send Reminder (not wired to any workspace) and tests it in DRY RUN on existing dunning steps (no emails)
API="/services/data/v$ORG_API"
echo "BAL $(sf data query -q "SELECT Name, TotalInvoiceBalance FROM CollectionPlan WHERE Id IN ('1Eui80000000llJCAQ','1Eui80000000ldFCAQ','1Eui80000000kxJCAQ')" --target-org target --json | jq -c "[.result.records[] | del(.attributes)]")"
echo "DEPLOY $(sf project deploy start --source-dir deploy/dunning-reminder --target-org target --wait 20 --json 2>&1 | jq -c '{s: .result.status, m: .message, e: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}')"
for sid in $(sf data query -q "SELECT Id FROM FulfillmentStep WHERE FulfillmentPlan.SourceIdentifier = '1Eui80000000llJCAQ' AND StepType = 'AutoTask' LIMIT 1" --target-org target --json | jq -r '.result.records[].Id') $(sf data query -q "SELECT Id FROM FulfillmentStep WHERE FulfillmentPlan.UsageType = 'Billing' AND StepType = 'AutoTask' AND FulfillmentPlan.SourceIdentifier IN ('1Eui80000000llJCAQ','1Eui80000000ldFCAQ') LIMIT 2" --target-org target --json | jq -r '.result.records[].Id'); do
  echo "DRYRUN $sid $(sf api request rest "$API/actions/custom/flow/MB_Dunning_Send_Reminder" --method POST --body "{\"inputs\":[{\"FulfillmentStepId\":\"$sid\",\"DryRun\":true}]}" --target-org target 2>&1 | jq -c '[.[]? | {isSuccess, Result: .outputValues.Result, errors}]')"
done
