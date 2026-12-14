#!/usr/bin/env bash
# CHANGES QA (debug + test opportunity 006i8000003UMqzAAG): trace the running user, reopen and re-close the test opportunity, print flow errors
OPP=${OPP:-006i8000003UZjNAAW}; QUOTE=${QUOTE:-0Q0i8000000CQd3CAG}; API="/services/data/v$ORG_API"
U=$(sf org display user --target-org target --json | jq -r '.result.id')
DL=$(sf data query --use-tooling-api --query "SELECT Id FROM DebugLevel WHERE DeveloperName = 'MB_Coupon_Debug'" --target-org target --json | jq -r '.result.records[0].Id // empty')
[ -z "$DL" ] && DL=$(sf data create record --use-tooling-api --sobject DebugLevel --values "DeveloperName=MB_Coupon_Debug MasterLabel=MB_Coupon_Debug ApexCode=FINE ApexProfiling=NONE Callout=INFO Database=INFO System=DEBUG Validation=INFO Visualforce=NONE Workflow=FINE" --target-org target --json | jq -r '.result.id')
for id in $(sf data query --use-tooling-api --query "SELECT Id FROM TraceFlag WHERE TracedEntityId = '$U'" --target-org target --json | jq -r '.result.records[]?.Id'); do sf data delete record --use-tooling-api --sobject TraceFlag --record-id "$id" --target-org target >/dev/null; done
S=$(date -u +%Y-%m-%dT%H:%M:%SZ); E=$(date -u -d '+1 hours' +%Y-%m-%dT%H:%M:%SZ)
echo "TRACE $(sf data create record --use-tooling-api --sobject TraceFlag --values "TracedEntityId=$U DebugLevelId=$DL LogType=USER_DEBUG StartDate=$S ExpirationDate=$E" --target-org target --json | jq -c '{status, message}')"
echo "REOPEN $(sf api request rest "$API/sobjects/Opportunity/$OPP" --method PATCH --body '{"StageName":"Prospecting"}' --target-org target 2>&1 | tr -d '\n' | head -c 400)"
echo "QSTATUS $(sf api request rest "$API/sobjects/Quote/$QUOTE" --method PATCH --body '{"Status":"Presented"}' --target-org target 2>&1 | tr -d '\n' | head -c 400)"
sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"graph\":{\"graphId\":\"rp\",\"records\":[{\"referenceId\":\"q1\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$QUOTE\"}}}]}}" --target-org target >/dev/null 2>&1
sleep 8
echo "Q $(sf data query --query "SELECT Status, CalculationStatus FROM Quote WHERE Id='$QUOTE'" --target-org target --json | jq -c '[.result.records[] | del(.attributes)]')"
echo "WON $(sf api request rest "$API/sobjects/Opportunity/$OPP" --method PATCH --body '{"StageName":"Closed Won","Win_Reason__c":"Product/Service Fit"}' --target-org target 2>&1 | tr -d '\n' | head -c 600)"
sleep 120
for id in $(sf data query --use-tooling-api --query "SELECT Id FROM ApexLog WHERE StartTime >= $S ORDER BY StartTime" --target-org target --json | jq -r '.result.records[].Id'); do
  body=$(sf api request rest "$API/tooling/sobjects/ApexLog/$id/Body" --target-org target 2>/dev/null)
  echo "$body" | grep -E "FLOW_START_INTERVIEW_BEGIN|FLOW_ELEMENT_ERROR|FLOW_ELEMENT_FAULT|FATAL_ERROR|EXCEPTION_THROWN|FLOW_CREATE_INTERVIEW_ERROR|FLOW_ELEMENT_BEGIN.*(Create_Order|Get_Location|Count_Location|Check_Synced|Get_Synced)|FLOW_ACTIONCALL_DETAIL|VALIDATION_FAIL" | grep -i -E "closed_won|Create_Order|Location|error|fault|exception|ACTIONCALL" | grep -v -E "Dbc5[FG]AAR|DbgA[TU]AAZ|DauU[xy]AAJ" | sed -E 's/^[0-9:.]+ \([0-9]+\)\|//' | cut -c1-600 | head -30 | sed 's/^/LOG /'
done
echo "OPP $(sf data query --query "SELECT StageName, Created_Order__r.OrderNumber, Order_Creation_Status__c, Order_Creation_Error__c FROM Opportunity WHERE Id='$OPP'" --target-org target --json | jq -c '[.result.records[] | del(.attributes)]')"
echo "ORDERS $(sf data query --query "SELECT OrderNumber, Status, EffectiveDate, Account.Name, Billing_Account__r.Name, BillToContact.Name, ShippingStreet FROM Order WHERE QuoteId='$QUOTE'" --target-org target --json | jq -c '[.result.records[] | del(.attributes)]')"
