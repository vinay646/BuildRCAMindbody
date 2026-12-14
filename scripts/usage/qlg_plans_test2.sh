#!/usr/bin/env bash
# CHANGES QA: redeploy MbAddLocationPlans, rerun on test quote 0Q0i8000000CNGzCAO (Starter Downtown, Ultimate Uptown), then rerun (skip)
B=deploy/qlg/main/default
echo "DEPLOY $(sf project deploy start --source-dir $B/classes --target-org target --wait 30 --json 2>&1 | jq -c '{status: .result.status, err: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | "\(.fullName): \(.problem)"]}')"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
QUOTE=0Q0i8000000CNGzCAO; L1=001i800000DPUcxAAH; L2=001i800000DObOlAAL
run() { sed -e "s/QUOTE_ID/$QUOTE/" -e "s/PLANS/'$L1:MB-STR', '$L2:MB-ULT'/" scripts/usage/apex/qlg_plans_run.apex > /tmp/run.apex; ./scripts/run-apex.sh /tmp/run.apex "qlg plans $1"; }
echo "== first run"; run 1
echo "LINES $(q "SELECT QuoteLineGroup.Name, Product2.ProductCode, NetUnitPrice, NetTotalPrice, StartDate, EndDate, SubscriptionTerm, BillingFrequency, Location_Account__r.Name FROM QuoteLineItem WHERE QuoteId='$QUOTE' ORDER BY QuoteLineGroup.SortOrder, Product2.ProductCode")"
echo "== second run (should skip both)"; run 2
echo "COUNT $(q "SELECT COUNT(Id) n FROM QuoteLineItem WHERE QuoteId='$QUOTE'")"
