// Opens Groups Test Corp 12120545, selects Accelerate x4 in Managed Assets, clicks Swap; captures errors + requests. Stops at first error.
const { chromium } = require('playwright');
const fs = require('fs'), zlib = require('zlib');
(async () => {
  const url = process.argv[2];
  const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1400, height: 900 } });
  const log = [];
  p.on('request', r => { const d = r.postData() || ''; if (/aura|connect\/rev|sales-transaction/i.test(r.url()) && !/instrumentation|getActionOverrides/i.test(r.url()) && /wap|SalesTransaction|AssetLifecycle|lifecycle|amend/i.test(d)) log.push('REQ ' + r.url().slice(0,160) + ' ' + decodeURIComponent(d).replace(/aura\.context=.*$/s,'').slice(0, 6000)); });
  p.on('response', async r => { try { if (/aura|connect\/rev/i.test(r.url())) { const t = await r.text(); if (!/^!function|^\(function|^"use strict"/.test(t) && /Subscription Term|end date|wap/i.test(t)) log.push('RESP ' + t.slice(0, 6000)); } } catch (e) {} });
  const shot = async n => { const f = `/tmp/${n}.jpg`; await p.screenshot({ path: f, type: 'jpeg', quality: 30 }); console.log(`=====SHOT ${n}\n` + zlib.gzipSync(fs.readFileSync(f)).toString('base64') + '\n=====END'); };
  await p.goto(url, { waitUntil: 'domcontentloaded', timeout: 120000 });
  await p.waitForTimeout(15000);
  await p.getByRole('tab', { name: 'Assets', exact: true }).first().click().catch(e => console.log('TABERR ' + e.message));
  await p.waitForTimeout(8000); await shot('1_assets');
  await p.mouse.click(87, 526); await p.waitForTimeout(1500); await shot('1b_selected');
  await p.waitForTimeout(1500);
  const menu = p.locator('button[title*="More"], button:has-text("Show more actions"), lightning-button-menu button').filter({ hasNotText: 'Amend' });
  console.log('MENUS ' + await menu.count());
  for (let i = 0; i < await menu.count(); i++) { const t = await menu.nth(i).getAttribute('title'); console.log('MENU ' + i + ' ' + t); }
  // the menu next to Cancel
  const cancelBtn = p.getByRole('button', { name: 'Cancel', exact: true }).first();
  const box = await cancelBtn.boundingBox(); console.log('CANCELBOX ' + JSON.stringify(box));
  if (box) await p.mouse.click(box.x + box.width + 22, box.y + box.height / 2);
  await p.waitForTimeout(2000); await shot('2_menu');
  const items = await p.locator('[role=menuitem], lightning-menu-item').allInnerTexts(); console.log('ITEMS ' + JSON.stringify(items));
  await p.getByRole('menuitem', { name: /Swap/i }).first().click().catch(e => console.log('SWAPERR ' + e.message));
  await p.waitForTimeout(15000); await shot('3_after_swap');
  console.log('PAGETEXT ' + (await p.locator('body').innerText()).replace(/\s+/g,' ').slice(0, 2500));
  const toasts = await p.locator('.toastMessage, .slds-notify, [role=alert]').allInnerTexts(); console.log('TOASTS ' + JSON.stringify(toasts));
  const dialog = await p.locator('[role=dialog], .modal-container').allInnerTexts(); console.log('DIALOG ' + JSON.stringify(dialog).slice(0, 3000));
  const dlg = p.locator('[role=dialog]').last();
  await dlg.getByText('Swap', { exact: true }).first().click().catch(e => console.log('PICKERR ' + e.message.slice(0,150)));
  await dlg.getByLabel(/Date/).first().fill('Dec 29, 2026').catch(e => console.log('DATEERR ' + e.message.slice(0,150)));
  await p.waitForTimeout(1000); await shot('4_filled');
  await dlg.getByRole('button', { name: 'Next' }).first().click().catch(e => console.log('NEXTERR ' + e.message.slice(0,150)));
  await p.waitForTimeout(12000); await shot('5_after_next');
  console.log('DLG2 ' + (await dlg.innerText().catch(()=> '')).replace(/\s+/g,' ').slice(0, 2500));
  console.log('TOASTS2 ' + JSON.stringify(await p.locator('.toastMessage, .slds-notify, [role=alert]').allInnerTexts()));
  console.log(log.map(x => x.replace(/\s+/g, ' ')).join('\n'));
  await b.close();
})();
