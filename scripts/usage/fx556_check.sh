#!/usr/bin/env bash
# Read-only checks + one reprice of quote 00000556: is the FX conversion live in the active pricing procedure?
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
echo "ESV $(sf data query --use-tooling-api -q "SELECT Id, ApiName, VersionNumber, IsActive, LastModifiedDate, LastModifiedBy.Name FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' ORDER BY VersionNumber" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)]')"
echo "ESV2 $(q "SELECT Id, ApiName, VersionNumber, IsActive, LastModifiedDate, LastModifiedBy.Name FROM ExpressionSetVersion WHERE ExpressionSet.ApiName = 'RLM_DefaultPricingProcedure' ORDER BY VersionNumber")"
T=$(mktemp -d); cd $T; sf project generate --name p >/dev/null 2>&1; cd p
sf project retrieve start --metadata "ExpressionSetDefinition:RLM_DefaultPricingProcedure" --target-org target --json >/dev/null 2>&1
F=$(find . -name 'RLM_DefaultPricingProcedure.expressionSetDefinition-meta.xml' | head -1)
python3 - "$F" <<'P'
import sys,re
s=open(sys.argv[1]).read()
vers=re.findall(r'<versions>(.*?)</versions>',s,re.S)
for v in vers:
    act=re.search(r'<status>(\w+)</status>',v); num=re.search(r'<versionNumber>(\d+)</versionNumber>',v)
    steps=re.findall(r'<steps>.*?<name>([^<]+)</name>',v,re.S)
    names=[n for n in re.findall(r'<name>([^<]+)</name>',v)]
    fx=[n for n in names if 'Fx' in n or 'FX' in n or 'USD' in n]
    print("VERSION", num and num.group(1), act and act.group(1), "fx:", fx[:12])
    if act and act.group(1)=='Active':
        i=[k for k,n in enumerate(names) if 'Fx' in n or 'FX' in n]
        print("ACTIVE_NAMES", names[:60])
P
echo "DT $(q "SELECT Id, DeveloperName, Status, LastModifiedDate FROM DecisionTable WHERE DeveloperName IN ('MB_PBE_FX','Price_Book_Entries_V2')")"
echo "RECIPE $(q "SELECT PricingRecipe.DeveloperName, LookupTable.Name, PricingComponentType FROM PricingRecipeTableMapping WHERE LookupTable.Name LIKE '%FX%' OR LookupTable.Name LIKE '%Price Book%'" 2>&1 | head -c 600)"
QID=0Q0i80000009jKTCAY
r=$(sf api request rest "$API/connect/rev/sales-transaction/actions/place" --method POST --body "{\"pricingPref\":\"Force\",\"catalogRatesPref\":\"Skip\",\"configurationPref\":{\"configurationMethod\":\"Skip\"},\"taxPref\":\"Skip\",\"graph\":{\"graphId\":\"d\",\"records\":[{\"referenceId\":\"q\",\"record\":{\"attributes\":{\"type\":\"Quote\",\"method\":\"PATCH\",\"id\":\"$QID\"},\"Description\":null}}]}}" --target-org target 2>&1 | jq -c '{isSuccess, e: .errorResponse}'); sleep 8
echo "REPRICE $r -> $(q "SELECT Product2.ProductCode, ListPrice, UnitPrice FROM QuoteLineItem WHERE QuoteId = '$QID' AND ParentQuoteLineItemId = null")"
