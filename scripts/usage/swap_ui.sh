#!/usr/bin/env bash
# Opens the account in a headless browser and presses Swap on Accelerate x4 (stops at the first error/dialog; saves nothing)
U=$(sf org open --target-org target --url-only --path "/lightning/r/Account/001i800000DPZcbAAH/view" --json | jq -r '.result.url')
D=$(mktemp -d); cd "$D"; npm init -y >/dev/null; npm install playwright@1 >/dev/null 2>&1; npx playwright install --with-deps chromium >/dev/null 2>&1
cp "$GITHUB_WORKSPACE/scripts/usage/js/swap_ui.js" . ; node swap_ui.js "$U" 2>&1 | grep -v "^$"
