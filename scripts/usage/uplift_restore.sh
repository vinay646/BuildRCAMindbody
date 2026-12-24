#!/usr/bin/env bash
# CHANGES QA: restore Madhu's flow + Test Policy on the 7 open quotes; then try Test Policy settings on 00001115 MB-ACC; restore Flat/5 unless one gives a single uplift
API="/services/data/v$ORG_API"; P=1VCi800000004WfGAI
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
reprice() { sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"graph\":{\"graphId\":\"rp\",\"records\":[{\"referenceId\":\"q1\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$1\"}}}]}}" --target-org target 2>&1 | jq -c '.isSuccess'
  for i in 1 2 3 4 5 6; do sleep 10; S=$(q "SELECT CalculationStatus FROM Quote WHERE Id='$1'" | jq -r '.[0].CalculationStatus'); [[ "$S" == Completed* ]] && break; done; }
echo "ACTIVATE $(sf project deploy start --source-dir deploy/qa-uplift-fix/main/default/flowDefinitions --target-org target --wait 30 --json 2>&1 | jq -c '.result.status')"
echo "ACTIVE NOW $(sf data query --use-tooling-api --query "SELECT ActiveVersion.VersionNumber FROM FlowDefinition WHERE DeveloperName = 'Quote_Line_Item_Set_Price_Revision_Policy_and_Uplift'" --target-org target --json | jq -c '[.result.records[].ActiveVersion.VersionNumber]')"
QS="'0Q0i8000000GKVpCAO','0Q0i8000000GPVVCA4','0Q0i8000000GPs5CAG','0Q0i8000000Gh2bCAC','0Q0i8000000GjM9CAK','0Q0i8000000GjkLCAS','0Q0i8000000Go8vCAC'"
F=$(mktemp --suffix .csv); echo "Id,PriceRevisionPolicyId" > $F
q "SELECT Id FROM QuoteLineItem WHERE QuoteId IN ($QS) AND PriceRevisionPolicyId = null AND QuoteActionId = null" | jq -r ".[] | \"\(.Id),$P\"" >> $F
echo "RESTORE LINES $(($(wc -l < $F)-1)) $(sf data update bulk --sobject QuoteLineItem --file $F --target-org target --wait 10 --json 2>&1 | jq -c '.status')"
for QID in ${QS//\'/}; do QID=${QID//,/ }; done
for QID in $(echo $QS | tr -d "'" | tr ',' ' '); do echo "REPRICE $QID $(reprice $QID)"; done
echo "WITH POLICY NOW $(q "SELECT COUNT(Id) n FROM QuoteLineItem WHERE QuoteId IN ($QS) AND PriceRevisionPolicyId != null")"
# --- policy settings tests
echo "TYPES $(sf sobject describe --sobject PriceRevisionPolicy --target-org target --json | jq -c '[.result.fields[] | select(.name=="PolicyType") | .picklistValues[].value]')"
echo "ORIG $(q "SELECT PolicyType, Formula FROM PriceRevisionPolicy WHERE Id='$P'")"
L=$(q "SELECT Id FROM QuoteLineItem WHERE Quote.QuoteNumber='00001115' AND Product2.ProductCode='MB-ACC'" | jq -r '.[0].Id'); Q=0Q0i8000000GjkLCAS
sf data update record --sobject QuoteLineItem --record-id $L --values "UnitPriceUplift=5 PriceRevisionPolicyId=$P" --target-org target >/dev/null 2>&1
t() { R=$(sf data update record --sobject PriceRevisionPolicy --record-id $P --values "$1" --target-org target --json 2>&1 | jq -c '.status, .message' | tr '\n' ' ')
  reprice $Q >/dev/null; echo "TEST [$1] upd=$R -> $(q "SELECT NetUnitPrice FROM QuoteLineItem WHERE Id='$L'")"; }
for TY in $(sf sobject describe --sobject PriceRevisionPolicy --target-org target --json | jq -r '.result.fields[] | select(.name=="PolicyType") | .picklistValues[].value'); do
  t "PolicyType=$TY Formula=5"; t "PolicyType=$TY Formula=0"
done
t "PolicyType=Flat Formula=5"
echo "FINAL POLICY $(q "SELECT PolicyType, Formula FROM PriceRevisionPolicy WHERE Id='$P'") LINE $(q "SELECT NetUnitPrice FROM QuoteLineItem WHERE Id='$L'")"
