#!/usr/bin/env bash
# Read-only dry run of the shots2 selection (no browser)
sed -n '1,/^jq -n/p' scripts/usage/shots2.sh | sed '$d' > /tmp/sel.sh; bash /tmp/sel.sh
