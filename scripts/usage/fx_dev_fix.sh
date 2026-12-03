#!/usr/bin/env bash
# CHANGES dev: restore FX context mappings, apply FX pricing steps with auto-rollback, run the FX quote test
./scripts/usage/fx_ctx.sh && ./scripts/usage/fx_pp_apply.sh && ./scripts/usage/fx_test.sh
