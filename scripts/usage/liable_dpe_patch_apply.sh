#!/usr/bin/env bash
# CHANGES the org: deploys the Create_Liable_Summary_v4 overage fix (see liable_dpe_patch.sh)
APPLY=1 exec "$(dirname "$0")/liable_dpe_patch.sh"
