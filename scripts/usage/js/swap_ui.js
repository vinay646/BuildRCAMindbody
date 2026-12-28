// Opens Groups Test Corp 12120545, selects Accelerate x4 in Managed Assets, clicks Swap; captures errors + requests. Stops at first error.
const { chromium } = require('playwright');
const fs = require('fs'), zlib = require('zlib');
(async () => {
  const url = process.argv[2];
  const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1400, height: 900 } });
  const log = [];
  p.on('request', r => { const d = r.postData() || ''; if (/aura|connect\/rev|sales-transaction/i.test(r.url()) && /wap|Amend|Pricing|SalesTransaction|place/i.test(d)) log.push('REQ ' + r.url().slice(0,120) + ' ' + decodeURIComponent(d).slice(0, 4000)); });
  p.on('response', async r => { try { if (/aura|connect\/rev/i.test(r.url())) { const t = await r.text(); if (/Subscription Term|end date|wap/i.test(t)) log.push('RESP ' + t.slice(0, 4000)); } } catch (e) {} });
  const shot = async n => { const f = `/tmp/${n}.jpg`; await p.screenshot({ path: f, type: 'jpeg', quality: 30 }); console.log(`=====SHOT ${n}\n` + zlib.gzipSync(fs.readFileSync(f)).toString('base64') + '\n=====END'); };
  await p.goto(url, { waitUntil: 'domcontentloaded', timeout: 120000 });
  await p.waitForTimeout(15000);
  await p.getByRole('tab', { name: 'Assets', exact: true }).first().click().catch(e => console.log('TABERR ' + e.message));
  await p.waitForTimeout(8000); await shot('1_assets');
  const row = p.getByRole('row', { name: /1,022\.20/ }).first();
  console.log('ROWS ' + await p.getByRole('row', { name: /1,022\.20/ }).count());
  await row.getByRole('checkbox').first().check({ force: true, timeout: 10000 }).catch(async e => { console.log('ROWERR1 ' + e.message.slice(0,200)); await row.locator('.slds-checkbox_faux, .slds-checkbox__label, label').first().click({ force: true, timeout: 10000 }).catch(e2 => console.log('ROWERR2 ' + e2.message.slice(0,200))); });
  console.log('CHECKED ' + await row.getByRole('checkbox').first().isChecked().catch(()=> 'n/a'));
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
  const toasts = await p.locator('.toastMessage, .slds-notify, [role=alert]').allInnerTexts(); console.log('TOASTS ' + JSON.stringify(toasts));
  const dialog = await p.locator('[role=dialog], .modal-container').allInnerTexts(); console.log('DIALOG ' + JSON.stringify(dialog).slice(0, 3000));
  console.log(log.map(x => x.replace(/\s+/g, ' ')).join('\n'));
  await b.close();
})();
