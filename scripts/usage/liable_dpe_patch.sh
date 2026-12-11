#!/usr/bin/env bash
# Liable Summary overage fix, ported from SalesforceLabs/revenue-cloud-foundations tasks/rlm_patch_liable_summary_dpe.py (Apache-2.0).
# The stock Create_Liable_Summary_v4 computes
#   TotalBillingAmount = {OverageUnits} * (IF(ISNULL({CmtNetUnitRate}) , {NetUnitRate} , {CmtNetUnitRate}))
# For an asset with no commitment, CmtNetUnitRate comes from a join with no row and the ISNULL branch picks the
# wrong side, so UsageBillingPeriodItem.OverageAmount bills 0. The patch uses `!= null` instead.
# Default: DRY RUN (reports only). sh:liable_dpe_patch_apply deploys it.
set -uo pipefail
DEF=Create_Liable_Summary_v4
STOCK='{OverageUnits} * (IF(ISNULL({CmtNetUnitRate}) , {NetUnitRate} , {CmtNetUnitRate}))'
PATCHED='{OverageUnits} * (IF({CmtNetUnitRate} != null , {CmtNetUnitRate} , {NetUnitRate}))'
APPLY=${APPLY:-0}
W=$(mktemp -d)
retrieve() { rm -rf "$1"; sf project retrieve start --metadata "BatchCalcJobDefinition:$DEF" --target-org target --target-metadata-dir "$1" --unzip --wait 10 --json >/dev/null 2>&1; find "$1" -name "$DEF.batchCalcJobDefinition" | head -1; }
deploy() { sf project deploy start --metadata-dir "$1" --target-org target --wait 10 --json | jq -r '"deploy \(.status) \(.result.status // "") \(.message // "")"'; }
F=$(retrieve "$W/r"); [ -z "$F" ] && { echo "$DEF not on this org"; exit 0; }
B=$(dirname "$(dirname "$F")")
python3 - "$F" "$STOCK" "$PATCHED" <<'PY' > "$W/state"
import sys,re; t=open(sys.argv[1]).read(); s=re.findall(r'<status>(\w+)</status>',t)
print(('patched' if sys.argv[3] in t else 'stock' if t.count(sys.argv[2])==1 else 'unknown'), s[0] if len(s)==1 else '?')
PY
read -r KIND STATUS < "$W/state"; echo "$DEF: expression=$KIND status=$STATUS apply=$APPLY"
[ "$KIND" = "unknown" ] && { echo "Expression differs from the stock one: left as is (Salesforce may have fixed it)."; exit 0; }
[ "$KIND" = "patched" ] && [ "$STATUS" = "Active" ] && { echo "Already patched and Active."; exit 0; }
[ "$APPLY" = "0" ] && { echo "DRY RUN: would patch and leave Active. Run sh:liable_dpe_patch_apply."; exit 0; }
cp "$F" "$W/original"
if [ "$KIND" = "stock" ] && [ "$STATUS" = "Active" ]; then
  sed -i 's#<status>Active</status>#<status>Inactive</status>#' "$F"; echo "deactivate: $(deploy "$B")"
fi
python3 - "$W/original" "$F" "$STOCK" "$PATCHED" <<'PY'
import sys,re; t=open(sys.argv[1]).read().replace(sys.argv[3],sys.argv[4]); t=re.sub(r'<status>\w+</status>','<status>Active</status>',t); open(sys.argv[2],'w').write(t)
PY
R=$(deploy "$B"); echo "patch: $R"
if ! echo "$R" | grep -q "Succeeded"; then
  cp "$W/original" "$F"; echo "restore: $(deploy "$B")"; exit 1
fi
F2=$(retrieve "$W/c"); grep -qF "$PATCHED" "$F2" && grep -q '<status>Active</status>' "$F2" && echo "VERIFIED: patched and Active" || echo "WARNING: read-back does not show patched + Active"
