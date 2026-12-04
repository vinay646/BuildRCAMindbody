#!/usr/bin/env bash
# Read-only: diff the org's MB_PBE_FX lookup table against deploy/fx-dt2
R=$PWD; T=$(mktemp -d); cd $T; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "DecisionTable:MB_PBE_FX" --target-org target >/dev/null 2>&1
f=$(find . -name "MB_PBE_FX.decisionTable-meta.xml" | head -1); g=$(find $R/deploy/fx-dt2 -name "MB_PBE_FX.decisionTable-meta.xml" | head -1)
echo "DIFFSTART"; diff <(sed 's/^\s*//' "$g") <(sed 's/^\s*//' "$f"); echo "DIFFEND"
grep -n -i "filter\|sourceCriteria\|sourceObject\|conditionCriteria" "$f" | sed 's/^/ORG /'
