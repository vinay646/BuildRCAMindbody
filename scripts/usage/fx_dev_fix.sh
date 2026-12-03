#!/usr/bin/env bash
# CHANGES the org: registers the MB USD Price Book Entries lookup table in the active pricing recipe (ListPrice), then FX pricing steps (auto-rollback) and the FX quote test
RC=$(sf data query -q "SELECT Id FROM PricingRecipe WHERE IsActive = true LIMIT 1" --target-org target --json | jq -r '.result.records[0].Id')
DT=$(sf data query -q "SELECT Id FROM DecisionTable WHERE DeveloperName = 'MB_USD_Price_Book_Entries'" --target-org target --json | jq -r '.result.records[0].Id')
if [ "$DT" = null ]; then sf project deploy start --source-dir deploy/fx-dt --target-org target --wait 30 --json | jq -c '{s: .result.status}'; sleep 5
  DT=$(sf data query -q "SELECT Id FROM DecisionTable WHERE DeveloperName = 'MB_USD_Price_Book_Entries'" --target-org target --json | jq -r '.result.records[0].Id'); fi
HAVE=$(sf data query -q "SELECT Id FROM PricingRecipeTableMapping WHERE PricingRecipeId = '$RC' AND LookupTableId = '$DT'" --target-org target --json | jq -r '.result.totalSize')
[ "$HAVE" = 0 ] && sf data create record -s PricingRecipeTableMapping -v "PricingRecipeId=$RC LookupTableId=$DT PricingComponentType=ListPrice" --target-org target --json | jq -c '{status, id: .result.id, message}'
echo "recipe $RC dt $DT"
./scripts/usage/fx_pp_apply.sh && ./scripts/usage/fx_test.sh
