#!/usr/bin/env bash
# CHANGES QA: stop double renewal uplift.
# 1) deactivate Quote_Line_Item_Set_Price_Revision_Policy_and_Uplift  2) clear Test Policy from lines of open quotes
# 3) reprice those quotes  4) show before/after for affected lines
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "DEACTIVATE $(sf project deploy start --source-dir deploy/qa-uplift-fix/main/default/flowDefinitions --target-org target --wait 30 --json 2>&1 | jq -c '{status: .result.status, err: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}')"
echo "ACTIVE NOW $(sf data query --use-tooling-api --query "SELECT DeveloperName, ActiveVersion.VersionNumber FROM FlowDefinition WHERE DeveloperName = 'Quote_Line_Item_Set_Price_Revision_Policy_and_Uplift'" --target-org target --json | jq -c '[.result.records[] | {n: .DeveloperName, active: .ActiveVersion.VersionNumber}]')"
P=1VCi800000004WfGAI
echo "LOCKED (not changed) $(q "SELECT Quote.QuoteNumber, Quote.Status, COUNT(Id) n FROM QuoteLineItem WHERE PriceRevisionPolicyId='$P' AND Quote.Status NOT IN ('Draft','In Review') GROUP BY Quote.QuoteNumber, Quote.Status")"
BEFORE=$(q "SELECT Id, QuoteId, Quote.QuoteNumber, Quote.OriginalActionType, Product2.ProductCode, NetUnitPrice FROM QuoteLineItem WHERE PriceRevisionPolicyId='$P' AND Quote.Status IN ('Draft','In Review')")
echo "OPEN LINES $(echo "$BEFORE" | jq 'length') QUOTES $(echo "$BEFORE" | jq '[.[].QuoteId] | unique | length')"
# clear the policy (bulk update; #N/A = null)
F=$(mktemp --suffix .csv); echo "Id,PriceRevisionPolicyId" > $F; echo "$BEFORE" | jq -r '.[] | "\(.Id),#N/A"' >> $F
echo "CLEAR $(sf data update bulk --sobject QuoteLineItem --file $F --target-org target --wait 10 --json 2>&1 | jq -c '{status, s: .result.successfulRecords? // .result.processedRecords?, f: .result.failedRecords?, m: .message}')"
# reprice each open quote (pricing only)
for QID in $(echo "$BEFORE" | jq -r '[.[].QuoteId] | unique | .[]'); do
  R=$(sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"graph\":{\"graphId\":\"rp\",\"records\":[{\"referenceId\":\"q1\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$QID\"}}}]}}" --target-org target 2>&1 | jq -c '{ok: .isSuccess, e: [.errorResponse[]?.message][0:1]}' 2>/dev/null)
  echo "REPRICE $QID $R"
done
sleep 10
echo "LEFT WITH POLICY (open) $(q "SELECT COUNT(Id) n FROM QuoteLineItem WHERE PriceRevisionPolicyId='$P' AND Quote.Status IN ('Draft','In Review')")"
AFTER=$(q "SELECT Id, NetUnitPrice FROM QuoteLineItem WHERE Id IN ($(echo "$BEFORE" | jq -r '[.[] | select(.NetUnitPrice > 0) | "'"'"'"+.Id+"'"'"'"] | join(",")'))")
python3 - "$BEFORE" "$AFTER" <<'PY'
import sys,json
b=json.loads(sys.argv[1]); a={x['Id']:x['NetUnitPrice'] for x in json.loads(sys.argv[2])}
for x in b:
    if (x.get('NetUnitPrice') or 0)>0:
        print('CHANGE', x['Quote']['QuoteNumber'], x['Quote'].get('OriginalActionType') or 'New', x['Product2']['ProductCode'], x['NetUnitPrice'], '->', a.get(x['Id']))
PY
