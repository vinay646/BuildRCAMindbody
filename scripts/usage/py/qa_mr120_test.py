# CREATES test data in QA (names start "QA TEST MR-120"): runs the MR-120 test steps (Closed Won creates the order)
import json, subprocess, time, datetime, os
API = f"/services/data/v{os.environ.get('ORG_API','62.0')}"
S = datetime.datetime.utcnow().strftime('%H%M%S'); D = datetime.date.today().isoformat()
E2 = (datetime.date.today() + datetime.timedelta(days=364)).isoformat()
def sf(*a):
    r = subprocess.run(["sf", *a, "--target-org", "target", "--json"], capture_output=True, text=True)
    try: return json.loads(r.stdout)
    except Exception: return {"status": 1, "message": (r.stdout + r.stderr)[:300]}
def q(soql):
    r = sf("data", "query", "--query", soql); return [{k: v for k, v in x.items() if k != "attributes"} for x in r.get("result", {}).get("records", [])]
def one(soql):
    r = q(soql); return r[0] if r else {}
def rest(method, path, body=None):
    a = ["api", "request", "rest", API + path, "--method", method, "--header", "Sforce-Duplicate-Rule-Header: allowSave=true"]
    if body is not None: a += ["--body", json.dumps(body)]
    r = subprocess.run(["sf", *a, "--target-org", "target"], capture_output=True, text=True)
    try: return json.loads(r.stdout) if r.stdout.strip() else {}
    except Exception: return {"raw": r.stdout[:300]}
def create(obj, rec):
    r = rest("POST", f"/sobjects/{obj}", rec)
    if isinstance(r, dict) and r.get("id"): return r["id"], None
    return None, (r[0].get("message") if isinstance(r, list) and r else str(r))[:300]
def update(obj, i, rec):
    r = rest("PATCH", f"/sobjects/{obj}/{i}", rec)
    return None if not r else (r[0].get("message") if isinstance(r, list) and r else str(r))[:300]
RES = []
def check(t, ok, detail):
    RES.append((t, "PASS" if ok else "FAIL", detail)); print(f"{t}: {'PASS' if ok else 'FAIL'} - {detail}", flush=True)


ACC = "001i800000BtwGjAAJ"   # QA TEST MR-118 R2 account (NA)
PB = one("SELECT Id FROM Pricebook2 WHERE Name LIKE 'North America%' AND IsActive = true LIMIT 1")["Id"]
CPA = one(f"SELECT Id FROM ContactPointAddress WHERE ParentId = '{ACC}' LIMIT 1").get("Id")
CON = one(f"SELECT Id FROM Contact WHERE AccountId = '{ACC}' LIMIT 1").get("Id")
if not CON: CON, _ = create("Contact", {"LastName": "MR120 Billing", "AccountId": ACC, "Email": "mr120@example.com"})
addr = {"BillingStreet": "1 Test St", "BillingCity": "Austin", "BillingState": "Texas", "BillingPostalCode": "73301", "BillingCountry": "United States",
        "ShippingStreet": "1 Test St", "ShippingCity": "Austin", "ShippingState": "Texas", "ShippingPostalCode": "73301", "ShippingCountry": "United States"}
PBE = one(f"SELECT Id, Product2Id, UnitPrice FROM PricebookEntry WHERE Product2.ProductCode = 'MB-ULT' AND Pricebook2Id = '{PB}' AND CurrencyIsoCode = 'USD' AND IsActive = true AND ProductSellingModel.Name = 'Term Monthly' LIMIT 1")
def reprice(qid):
    rest("POST", "/actions/custom/apex/RepriceQuotesPST", {"inputs": [{"ids": qid}]}); time.sleep(45)
    return one(f"SELECT CalculationStatus FROM Quote WHERE Id = '{qid}'").get("CalculationStatus")
def deal(name, approve=True, present=True, final_reprice=True):
    o, e = create("Opportunity", {"Name": f"QA TEST MR-120 {name} {S}", "AccountId": ACC, "StageName": "Prospecting", "CloseDate": D, "Pricebook2Id": PB, "CurrencyIsoCode": "USD"})
    rec = {"Name": f"QA TEST MR-120 {name}", "OpportunityId": o, "Pricebook2Id": PB, "RLM_TermMonths__c": 36, "StartDate": D, "Billing_Frequency__c": "Monthly", "BillToContactId": CON, **addr}
    if CPA: rec.update({"Primary_Bill_To_Address__c": CPA, "Primary_Ship_To_Address__c": CPA})
    qid, e2 = create("Quote", rec)
    li, e3 = create("QuoteLineItem", {"QuoteId": qid, "Product2Id": PBE["Product2Id"], "PricebookEntryId": PBE["Id"], "Quantity": 2, "UnitPrice": PBE["UnitPrice"], "BillingFrequency": "Monthly", "PeriodBoundary": "Anniversary"})
    print(name, "opp", o, e or "", "quote", qid, e2 or "", "line", li, e3 or "", "priced:", reprice(qid))
    update("Quote", qid, {"Status": "In Review"}); time.sleep(15)
    if approve: update("Quote", qid, {"RLM_Approval_Status__c": "Approved", "Status": "Approved"}); time.sleep(5)
    if present: update("Quote", qid, {"Status": "Presented"}); time.sleep(5)
    st = one(f"SELECT Status, RLM_Approval_Status__c, CalculationStatus, IsSyncing FROM Quote WHERE Id = '{qid}'")
    print(name, "quote before win", st)
    if final_reprice: print(name, "final reprice:", reprice(qid))
    return o, qid, li
def opp(o): return one(f"SELECT StageName, Order_Creation_Status__c, Order_Creation_Error__c, Created_Order__c, ARR__c, MRR__c, One_Time_Value__c FROM Opportunity WHERE Id = '{o}'")
def orders(o): return q(f"SELECT Id, OrderNumber, Status, AccountId, Billing_Account__c, Pricebook2Id, CurrencyIsoCode, QuoteId, OpportunityId, EffectiveDate, BillToContactId FROM Order WHERE OpportunityId = '{o}'")

print("\n===== T1 approval pending")
o1, q1, _ = deal("T1", approve=False, present=False)
update("Quote", q1, {"RLM_Approval_Status__c": "Pending"}); e = update("Opportunity", o1, {"StageName": "Closed Won"})
check("T1 Closed Won blocked when the synced quote is not approved", opp(o1).get("StageName") != "Closed Won", f"message={e}")

print("\n===== T2 approved, not presented")
o2, q2, _ = deal("T2", present=False)
e = update("Opportunity", o2, {"StageName": "Closed Won"})
check("T2 Closed Won blocked when the synced quote is not Presented", opp(o2).get("StageName") != "Closed Won", f"message={e}")

print("\n===== T3 approved + presented + repriced (Ultimate x 2, 36 months, Annual)")
o3, q3, l3 = deal("T3")
e = update("Opportunity", o3, {"StageName": "Closed Won"}); time.sleep(60)
s = opp(o3); od = orders(o3); print("opp", s, "\norders", od)
check("T3 opportunity Closed Won and exactly one order", s.get("StageName") == "Closed Won" and len(od) == 1, f"save error={e} orders={len(od)}")
if od:
    O = od[0]; oi = q(f"SELECT Product2.ProductCode, Quantity, UnitPrice, StartDate, EndDate, BillingFrequency, BillingTreatmentId, LegalEntityId, ProductSellingModelId FROM OrderItem WHERE OrderId = '{O['Id']}'")
    ql = one(f"SELECT Quantity, NetUnitPrice, StartDate, EndDate, BillingFrequency, BillingTreatmentId, LegalEntityId FROM QuoteLineItem WHERE Id = '{l3}'")
    print("order lines", oi, "\nquote line", ql)
    check("T3 order header from the quote", O.get("QuoteId") == q3 and O.get("AccountId") == ACC and O.get("Pricebook2Id") == PB and O.get("CurrencyIsoCode") == "USD", f"quote={O.get('QuoteId') == q3} account={O.get('AccountId') == ACC} pricebook={O.get('Pricebook2Id') == PB} currency={O.get('CurrencyIsoCode')} start={O.get('EffectiveDate')} payer={O.get('Billing_Account__c')} billTo={O.get('BillToContactId')}")
    m = [x for x in oi if x["Product2"]["ProductCode"] == "MB-ULT"]
    ok = m and m[0]["Quantity"] == ql["Quantity"] and abs((m[0]["UnitPrice"] or 0) - (ql["NetUnitPrice"] or 0)) < 0.01 and m[0]["StartDate"] == ql["StartDate"] and m[0]["EndDate"] == ql["EndDate"] and m[0]["BillingFrequency"] == ql["BillingFrequency"] and m[0]["BillingTreatmentId"] == ql["BillingTreatmentId"] and m[0]["LegalEntityId"] == ql["LegalEntityId"]
    check("T3 order line matches the quote line (qty, net price, dates, frequency, billing treatment, legal entity)", bool(ok), f"order={m[0] if m else None} quote={ql}")
    check("T3 Created Order filled on the opportunity", s.get("Created_Order__c") == O["Id"], f"Created_Order__c={s.get('Created_Order__c')} order={O['Id']}")
    qa = one(f"SELECT ARR__c, MRR__c, TotalPrice FROM Quote WHERE Id = '{q3}'")
    check("T3 ARR / MRR stamped (MRR = monthly net x qty)", s.get("MRR__c") and abs(s["MRR__c"] - (ql["NetUnitPrice"] or 0) * ql["Quantity"]) < 1, f"opp ARR={s.get('ARR__c')} MRR={s.get('MRR__c')} one-time={s.get('One_Time_Value__c')} | quote ARR={qa.get('ARR__c')} MRR={qa.get('MRR__c')} | expected MRR={(ql['NetUnitPrice'] or 0) * ql['Quantity']}")
    time.sleep(30); check("T3 order activated automatically", one(f"SELECT Status FROM Order WHERE Id = '{O['Id']}'").get("Status") == "Activated", f"status={one(chr(32).join(['SELECT Status FROM Order WHERE Id =', repr(O['Id'])])).get('Status')}")

print("\n===== T4 save the won opportunity again")
update("Opportunity", o3, {"Description": "saved again"}); time.sleep(30)
check("T4 still one order after saving again", len(orders(o3)) == 1, f"orders={len(orders(o3))}")

print("\n===== T6 re-open the won opportunity")
e = update("Opportunity", o3, {"StageName": "Prospecting"})
check("T6 re-open blocked", opp(o3).get("StageName") == "Closed Won" and e is not None, f"message={e}")

print("\n===== T5 billing treatment removed from the line")
o5, q5, l5 = deal("T5", final_reprice=False)
e1 = update("QuoteLineItem", l5, {"BillingTreatmentId": None}); print("remove billing treatment:", e1)
print("reprice:", reprice(q5))
e = update("Opportunity", o5, {"StageName": "Closed Won"}); time.sleep(45)
s = opp(o5); tasks = q(f"SELECT Subject, Status FROM Task WHERE WhatId = '{o5}'")
print("opp", s, "tasks", tasks, "orders", len(orders(o5)))
check("T5 opportunity stays Closed Won when order creation fails", s.get("StageName") == "Closed Won", f"save error={e}")
check("T5 error recorded and a task for the owner", s.get("Order_Creation_Status__c") == "Failed" and bool(s.get("Order_Creation_Error__c")) and len(tasks) > 0, f"status={s.get('Order_Creation_Status__c')} error={(s.get('Order_Creation_Error__c') or '')[:150]} tasks={tasks}")

print("\n===== Real-life path: quote edited after pricing (no final reprice)")
o7, q7, _ = deal("T7", final_reprice=False)
print("calc status before win:", one(f"SELECT CalculationStatus FROM Quote WHERE Id = '{q7}'").get("CalculationStatus"))
e = update("Opportunity", o7, {"StageName": "Closed Won"}); time.sleep(30)
print("T7 result", opp(o7), "save error", e, "orders", len(orders(o7)))

print("\n===== Invoice for the T3 order")
od = orders(o3)
if od:
    acc = od[0]["AccountId"]; bs = [x["Id"] for x in q(f"SELECT Id FROM BillingSchedule WHERE ReferenceEntityId = '{od[0]['Id']}'")]
    print("billing schedules", len(bs))
    if bs:
        r = rest("POST", "/commerce/invoicing/invoices/collection/actions/generate", {"billingScheduleIds": bs, "action": "Draft", "invoiceDate": D, "targetDate": D}); print("generate", str(r)[:300]); time.sleep(60)
        inv = q(f"SELECT DocumentNumber, Status, TotalAmount, BillingAccount.Name FROM Invoice WHERE Id IN (SELECT InvoiceId FROM InvoiceLine WHERE BillingSchedule.ReferenceEntityId = '{od[0]['Id']}')")
        check("E2E invoice created from the order", len(inv) > 0, f"invoices={inv}")
    else: check("E2E billing schedules created for the order", False, "none")
print("\nSUMMARY"); [print(f"{r[1]}  {r[0]}") for r in RES]
print("quotes", [one(f"SELECT QuoteNumber FROM Quote WHERE Id = '{x}'").get("QuoteNumber") for x in (q1, q2, q3, q5, q7)])
