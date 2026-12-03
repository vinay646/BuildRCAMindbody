#!/usr/bin/env bash
# CHANGES dev: FX decision table status, then FX pricing steps with auto-rollback, then the FX quote test
sf data query -q "SELECT DeveloperName, Status, LastSyncDate FROM DecisionTable WHERE DeveloperName IN ('MB_USD_Price_Book_Entries','Price_Book_Entry_Decision_Table_v2')" --target-org target 2>&1 | tail -4
./scripts/usage/fx_pp_apply.sh && ./scripts/usage/fx_test.sh
