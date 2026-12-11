#!/usr/bin/env bash
# Refresh every stale decision table (see dt_freshness.sh)
REFRESH=1 exec "$(dirname "$0")/dt_freshness.sh"
