#!/usr/bin/env bash
# CHANGES QA: add QuoteLineGroup.Name column to the quote line editor on RLM_Quote_Record_Page (live copy retrieved first), then UI check
set -u
ROOT=$(pwd); W=$(mktemp -d); cd "$W"; sf project generate --name c >/dev/null 2>&1; cd c
sf project retrieve start --metadata "FlexiPage:RLM_Quote_Record_Page" --target-org target >/dev/null 2>&1
F=$(find . -name "RLM_Quote_Record_Page.flexipage-meta.xml"); echo "RETRIEVED $F"
python3 - "$F" <<'PY'
import sys,re
p=sys.argv[1]; s=open(p).read()
i=s.find('runtime_rca:salesTxnLineTable'); st=s.rfind('<componentInstance>',0,i)
blk=s[st:i]
if 'QuoteLineItem.QuoteLineGroup.Name[QuoteLineGroup]' in blk: print('ALREADY PRESENT'); sys.exit(0)
anchor='<value>QuoteLineItem.Product2.Name[Product2]</value>'
k=blk.find('<name>displayFields</name>'); a=blk.find(anchor,k); e=blk.find('</valueListItems>',a)+len('</valueListItems>')
ind=re.search(r'\n(\s*)<valueListItems>',blk[k:a]).group(1)
new=blk[:e]+'\n'+ind+'<valueListItems>\n'+ind+'    <value>QuoteLineItem.QuoteLineGroup.Name[QuoteLineGroup]</value>\n'+ind+'</valueListItems>'+blk[e:]
s=s[:st]+new+s[i:]; open(p,'w').write(s); print('PATCHED')
PY
mkdir -p "$ROOT/deploy/qlg/main/default/flexipages"; cp "$F" "$ROOT/deploy/qlg/main/default/flexipages/RLM_Quote_Record_Page.flexipage-meta.xml"
echo "DEPLOY $(sf project deploy start --source-dir $(dirname $F) --target-org target --wait 30 --json 2>&1 | jq -c '{status: .result.status, err: [.result.details.componentFailures? | if type=="array" then .[] else . end | select(.!=null) | .problem]}')"
cd "$ROOT"; sleep 20
FRONT=$(sf org open --target-org target --url-only --json | jq -r '.result.url')
T=$(mktemp -d); (cd $T && npm init -y >/dev/null && npm i playwright@1.49.1 >/dev/null 2>&1 && npx playwright install --with-deps chromium >/dev/null 2>&1)
cat > $T/rows.mjs <<'JS'
import { chromium } from 'playwright';
const front = process.env.FRONTDOOR; const base = new URL(front).origin;
const browser = await chromium.launch(); const page = await browser.newPage({ viewport: { width: 1700, height: 1100 } });
await page.goto(front, { waitUntil: 'domcontentloaded', timeout: 90000 }); await page.waitForTimeout(12000);
await page.goto(`${base}/lightning/r/Quote/${process.env.QID}/view`, { waitUntil: 'domcontentloaded' }); await page.waitForTimeout(18000);
await page.getByRole('tab', { name: 'Quote Lines' }).first().click({ timeout: 8000 }); await page.waitForTimeout(18000);
console.log('UIROWS', JSON.stringify(await page.locator('[role="row"]').evaluateAll(els => els.map(e => (e.innerText || '').replace(/\s+/g, ' ').trim().slice(0, 120)))));
await browser.close();
JS
Q=$(sf data query --query "SELECT Id FROM Quote WHERE QuoteNumber = '00000841'" --target-org target --json | jq -r '.result.records[0].Id')
(cd $T && FRONTDOOR="$FRONT" QID="$Q" node rows.mjs)
git diff --stat deploy/qlg 2>/dev/null | tail -1
