#!/usr/bin/env bash
# CREATES test data in dev: MR-158 payer override test. New Parent-Pay location whose quote has Payer Override = MBPayer Parent 11300725
OVERRIDE=001hm00000CCro2AAD ./scripts/usage/payer_flows_test.sh
