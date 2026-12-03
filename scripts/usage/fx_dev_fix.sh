#!/usr/bin/env bash
# CHANGES the org: FX context (transient USD price attribute), FX pricing steps (auto-rollback), FX quote test
./scripts/usage/fx_ctx.sh && ./scripts/usage/fx_pp_apply.sh && ./scripts/usage/fx_test.sh
