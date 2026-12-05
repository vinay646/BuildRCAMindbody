#!/usr/bin/env bash
# CHANGES the org: deactivates and deletes the test copy MB_Collections_Create_Plans_Test
API="/services/data/v$ORG_API"
D=$(sf data query --use-tooling-api -q "SELECT Id FROM FlowDefinition WHERE DeveloperName = 'MB_Collections_Create_Plans_Test'" --target-org target --json | jq -r '.result.records[0].Id // empty'); echo "DEF $D"
[ -n "$D" ] && echo "DEACT $(sf api request rest "$API/tooling/sobjects/FlowDefinition/$D" --method PATCH --body '{"Metadata":{"activeVersionNumber":0}}' --target-org target 2>&1 | head -c 300)"
sleep 5
for v in $(sf data query --use-tooling-api -q "SELECT Id FROM Flow WHERE Definition.DeveloperName = 'MB_Collections_Create_Plans_Test'" --target-org target --json | jq -r '.result.records[].Id'); do ORG=$(sf org display --target-org target --json); TOK=$(echo "$ORG" | jq -r .result.accessToken); URL=$(echo "$ORG" | jq -r .result.instanceUrl); echo "DEL $v $(curl -s -o /dev/null -w "%{http_code}" -X DELETE -H "Authorization: Bearer $TOK" "$URL$API/tooling/sobjects/Flow/$v")"; done
echo "LEFT $(sf data query -q "SELECT ApiName, IsActive FROM FlowDefinitionView WHERE ApiName LIKE 'MB_Collections%'" --target-org target --json | jq -c '[.result.records[] | del(.attributes)]')"
