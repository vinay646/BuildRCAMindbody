#!/usr/bin/env bash
# CHANGES the org: redeploy MB Dunning - Send Reminder; dry-run checks (no emails)
API="/services/data/v$ORG_API"
echo "FLOW $(sf project deploy start --source-dir deploy/dunning-reminder --target-org target --wait 20 --json 2>&1 | jq -c "{s: .result.status}")"
for sid in $(sf data query -q "SELECT Id FROM FulfillmentStep WHERE FulfillmentPlan.SourceIdentifier = '1Eui80000000llJCAQ' AND StepType = 'AutoTask' LIMIT 2" --target-org target --json | jq -r ".result.records[].Id") 0000000000000000; do echo "DRYRUN $sid $(sf api request rest "$API/actions/custom/flow/MB_Dunning_Send_Reminder" --method POST --body "{\"inputs\":[{\"FulfillmentStepId\":\"$sid\",\"DryRun\":true}]}" --target-org target 2>&1 | jq -c "[.[]? | {isSuccess, Result: .outputValues.Result}]")"; done
