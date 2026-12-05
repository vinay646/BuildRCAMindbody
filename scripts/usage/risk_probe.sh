#!/usr/bin/env bash
# Read-only: Collection Plan risk/segment fields as the API sees them, and stored values
sf sobject describe --sobject CollectionPlan --target-org target --json | jq -c '[.result.fields[] | select((.label|test("(?i)risk|segment|profile")) or (.name|test("(?i)risk|segment|profile"))) | {name, label, type, restricted: .restrictedPicklist, values: [.picklistValues[]? | {v:.value, active}]}]' | sed 's/^/FIELDS /'
echo "STORED $(sf data query -q "SELECT OverdueRiskIndicator, CollectionPlanSegment, COUNT(Id) c FROM CollectionPlan GROUP BY OverdueRiskIndicator, CollectionPlanSegment" --target-org target --json | jq -c '[.result.records[] | del(.attributes)]')"
echo "UIAPI $(sf api request rest "/services/data/v$ORG_API/ui-api/object-info/CollectionPlan/picklist-values/012000000000000AAA/OverdueRiskIndicator" --target-org target 2>&1 | jq -c '[.values[]? | .value] // .' | head -c 400)"
echo "UIAPI2 $(sf api request rest "/services/data/v$ORG_API/ui-api/object-info/CollectionPlan/picklist-values/012000000000000AAA/CollectionPlanSegment" --target-org target 2>&1 | jq -c '[.values[]? | .value] // .' | head -c 400)"
