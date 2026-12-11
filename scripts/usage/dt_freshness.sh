#!/usr/bin/env bash
# Decision table freshness (read-only unless REFRESH=1).
# A decision table is a cache: a refresh copies source rows in and nothing re-reads them later.
# Rule (same as SalesforceLabs/revenue-cloud-foundations, decision-tables skill): a table is STALE when its
# source object changed at or after its last sync (full or incremental, whichever is later).
# Usage: sh:dt_freshness            report every Active table
#        sh:dt_freshness_refresh also queues a refresh of each stale table.
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null; }

T=$(q "SELECT Id, DeveloperName, SourceObject, LastSyncDate, LastIncrementalSyncDate, RefreshStatus FROM DecisionTable WHERE Status = 'Active' ORDER BY SourceObject" | jq -c '.result.records[]? | del(.attributes)')
declare -A MAXMOD; stale=0; fresh=0; nc=0; STALE_LIST=""
while read -r row; do
  [ -z "$row" ] && continue
  dn=$(echo "$row" | jq -r .DeveloperName); obj=$(echo "$row" | jq -r .SourceObject)
  full=$(echo "$row" | jq -r '.LastSyncDate // ""'); inc=$(echo "$row" | jq -r '.LastIncrementalSyncDate // ""')
  last=$(printf '%s\n%s\n' "$full" "$inc" | sort | tail -1)
  if [ -z "${MAXMOD[$obj]+x}" ]; then
    MAXMOD[$obj]=$(q "SELECT LastModifiedDate FROM $obj ORDER BY LastModifiedDate DESC LIMIT 1" | jq -r '.result.records[0].LastModifiedDate // "none"')
  fi
  m=${MAXMOD[$obj]}
  if [ "$m" = "none" ] || [ -z "$last" ]; then verdict="NOT COMPARABLE"; nc=$((nc+1))
  elif [[ "$m" > "$last" || "$m" == "$last" ]]; then verdict="STALE"; stale=$((stale+1)); STALE_LIST="$STALE_LIST $dn"
  else verdict="fresh"; fresh=$((fresh+1)); fi
  [ "$verdict" != "fresh" ] && printf '%-15s %-58s %-28s source changed %s | last sync %s\n' "$verdict" "$dn" "$obj" "${m:0:19}" "${last:0:19}"
done <<< "$T"
echo "SUMMARY fresh=$fresh stale=$stale not_comparable=$nc"
if [ "${REFRESH:-0}" = "1" ] && [ -n "$STALE_LIST" ]; then
  n=$(sf api request rest "$API/actions/standard/refreshDecisionTable" --target-org target 2>/dev/null | jq -r '.inputs[0].name')
  for dn in $STALE_LIST; do
    id=$(q "SELECT Id FROM DecisionTable WHERE DeveloperName='$dn'" | jq -r '.result.records[0].Id'); v=$id; echo "$n" | grep -qi name && v=$dn
    echo "REFRESH $dn $(sf api request rest "$API/actions/standard/refreshDecisionTable" --method POST --body "{\"inputs\":[{\"$n\":\"$v\"}]}" --target-org target 2>&1 | tr -d '\n' | grep -o '"isSuccess" *: *[a-z]*')"
  done
  echo "Refresh only queues: run this check again after a minute."
fi
