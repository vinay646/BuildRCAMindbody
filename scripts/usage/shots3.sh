#!/usr/bin/env bash
# Read-only: screenshots for the pricing & process deck (price breakdowns per scenario, payer fields, banners, ramp, approvals)
set -uo pipefail
cat > shots.json <<'J'
[
 {"name":"a1_hq_info","path":"/lightning/r/Account/001i800000C8Nv1AAF/view"},
 {"name":"a2_hq_hierarchy","path":"/lightning/r/Account/001i800000C8Nv1AAF/view","scroll":800},
 {"name":"a3_child_hierarchy","path":"/lightning/r/Account/001i800000C8Qw5AAF/view","scroll":800},
 {"name":"o1_opp_quotes","path":"/lightning/r/Opportunity/006i80000034o7mAAA/view","scroll":600},
 {"name":"p1_volume","path":"/lightning/r/Quote/0Q0i80000008wzhCAA/view","tab":"Quote Lines","click":"EUR 224.10","wait":16000},
 {"name":"p2_term","path":"/lightning/r/Quote/0Q0i80000008xpJCAQ/view","tab":"Quote Lines","click":"USD 449.10","wait":16000},
 {"name":"p3_frequency","path":"/lightning/r/Quote/0Q0i800000092H7CAI/view","tab":"Quote Lines","click":"USD 247.48","wait":16000},
 {"name":"p4_promo","path":"/lightning/r/Quote/0Q0i80000007Hk5CAE/view","tab":"Quote Lines","click":"USD 115.00","wait":16000},
 {"name":"p4b_promo_header","path":"/lightning/r/Quote/0Q0i80000007Hk5CAE/view","scroll":500},
 {"name":"p5_manual","path":"/lightning/r/Quote/0Q0i80000009QCzCAM/view","tab":"Quote Lines","click":"USD 379.24","wait":16000},
 {"name":"r1_reco","path":"/lightning/r/Quote/0Q0i80000008wzhCAA/view"},
 {"name":"r2_ramp","path":"/lightning/r/Quote/0Q0i800000044JZCAY/view","tab":"Quote Lines","wait":16000},
 {"name":"ap1_approvals","path":"/lightning/r/Quote/0Q0i800000092H7CAI/view","tab":"Approvals","wait":16000}
]
J
FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url')
T=$(mktemp -d); (cd $T && npm init -y >/dev/null && npm i playwright@1.49.1 >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1); echo "playwright ready: $?"
cp scripts/shots/shoot.mjs shots.json $T/; (cd $T && FRONTDOOR="$FRONT" node shoot.mjs); rm -rf shots; mkdir -p shots; cp $T/shots/*.png shots/ 2>/dev/null; ls shots
