#!/usr/bin/env bash
# READ ONLY: how the Swap button works in QA
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
FP=$(sf data query --use-tooling-api --query "SELECT DeveloperName FROM FlexiPage WHERE EntityDefinitionId='Account'" --target-org target --json | jq -r '.result.records[].DeveloperName')
for f in $FP; do sf project retrieve start --metadata "FlexiPage:$f" --target-org target >/dev/null 2>&1; done
echo "FLEXI WITH ASSETS"; grep -l -i "asset" force-app/main/default/flexipages/*.xml 2>/dev/null | while read x; do echo "== $(basename $x)"; python3 - "$x" <<'PY'
import sys,re
s=open(sys.argv[1]).read()
for m in re.finditer(r'<componentInstance>.*?</componentInstance>',s,re.S):
    c=m.group(0)
    if re.search('asset|swap',c,re.I):
        print('COMP', re.sub(r'\s+',' ',c)[:1500])
PY
done
echo "SWAP SEARCH APEX $(sf data query --use-tooling-api --query "SELECT Name FROM ApexClass WHERE Name LIKE '%Swap%' OR Name LIKE '%Upgrade%'" --target-org target --json | jq -c '[.result.records[].Name]')"
echo "SWAP LWC $(sf data query --use-tooling-api --query "SELECT DeveloperName FROM LightningComponentBundle WHERE DeveloperName LIKE '%wap%' OR DeveloperName LIKE '%pgrade%'" --target-org target --json | jq -c '[.result.records[].DeveloperName]')"
echo "SWAP FLOWS $(sf data query --use-tooling-api --query "SELECT DeveloperName, ActiveVersion.VersionNumber FROM FlowDefinition WHERE DeveloperName LIKE '%wap%'" --target-org target --json | jq -c '[.result.records[] | {n:.DeveloperName, a:.ActiveVersion.VersionNumber}]')"
echo "SWAP QUICK ACTIONS $(sf data query --use-tooling-api --query "SELECT DeveloperName, SobjectType, Type FROM QuickActionDefinition WHERE DeveloperName LIKE '%wap%'" --target-org target --json | jq -c '[.result.records[] | {n:.DeveloperName, o:.SobjectType, t:.Type}]')"
echo "SWAP LINES ANY $(q "SELECT Quote.QuoteNumber, Quote.Account.Name, Quote.CreatedBy.Name, Quote.CreatedDate, Product2.ProductCode, StartDate, EndDate, SubscriptionTerm, SubscriptionTermUnit, PeriodBoundary FROM QuoteLineItem WHERE Quote.CreatedDate = LAST_N_DAYS:7 AND Quote.OriginalActionType='Amend' AND Product2.ProductCode IN ('MB-ULT','MB-ENT','MB-STR') ORDER BY Quote.CreatedDate DESC LIMIT 8")"
echo "QLI TERM FIELDS $(sf sobject describe --sobject QuoteLineItem --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Term|EndDate|Swap";"i")) | .name]')"
echo "RLM SETTINGS $(q "SELECT DeveloperName, MasterLabel FROM RevenueManagementSetting" 2>&1 | head -c 200)"
