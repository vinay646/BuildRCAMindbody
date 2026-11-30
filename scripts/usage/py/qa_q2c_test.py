# CREATES test data in QA (names start "QA TEST MR-118/119"): runs the MR-118 and MR-119 test steps through the API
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

desc = sf("sobject", "describe", "--sobject", "Account")["result"]["fields"]
vert = next(f for f in desc if f["name"] == "Vertical__c")["picklistValues"][0]["value"]
PB = one("SELECT Id FROM Pricebook2 WHERE Name LIKE 'North America%' AND IsActive = true LIMIT 1")["Id"]
PBE = one(f"SELECT Id, Product2Id, UnitPrice FROM PricebookEntry WHERE Product2.ProductCode = 'MB-ULT' AND Pricebook2Id = '{PB}' AND CurrencyIsoCode = 'USD' AND IsActive = true AND ProductSellingModel.Name = 'Term Monthly' LIMIT 1")
LE = one("SELECT Id FROM LegalEntity LIMIT 1").get("Id")
addr = {"BillingStreet": "1 Test St", "BillingCity": "Austin", "BillingState": "Texas", "BillingPostalCode": "73301", "BillingCountry": "United States",
        "ShippingStreet": "1 Test St", "ShippingCity": "Austin", "ShippingState": "Texas", "ShippingPostalCode": "73301", "ShippingCountry": "United States"}
ACC, err = create("Account", {"Name": f"QA TEST MR-118 {S}", "Account_Level__c": "Corporate", "Vertical__c": vert, "Region__c": "NA", "CurrencyIsoCode": "USD", **addr})
print("account", ACC, err or "")
time.sleep(10)
CPA = {x["AddressType"]: x["Id"] for x in q(f"SELECT Id, AddressType FROM ContactPointAddress WHERE ParentId = '{ACC}'")}
print("contact point addresses", CPA)

def opp(name, amount=None):
    rec = {"Name": name, "AccountId": ACC, "StageName": "Prospecting", "CloseDate": D, "Pricebook2Id": PB, "CurrencyIsoCode": "USD"}
    if amount: rec["Amount"] = amount
    i, e = create("Opportunity", rec); print("opportunity", name, i, e or ""); return i
def quote(o, name, qty=2):
    rec = {"Name": name, "OpportunityId": o, "Pricebook2Id": PB, "RLM_TermMonths__c": 12, "StartDate": D, **{k: v for k, v in addr.items()}}
    if CPA.get("Billing"): rec["Primary_Bill_To_Address__c"] = CPA["Billing"]
    if CPA.get("Shipping"): rec["Primary_Ship_To_Address__c"] = CPA["Shipping"]
    i, e = create("Quote", rec)
    if not i: print("quote error", e); return None
    l = {"QuoteId": i, "Product2Id": PBE["Product2Id"], "PricebookEntryId": PBE["Id"], "Quantity": qty, "UnitPrice": PBE["UnitPrice"], "StartDate": D, "EndDate": E2, "BillingFrequency": "Monthly"}
    if LE: l["LegalEntityId"] = LE
    li, le = create("QuoteLineItem", l); print("quote", name, i, "line", li, le or ""); return i
def qn(i): return one(f"SELECT QuoteNumber FROM Quote WHERE Id = '{i}'").get("QuoteNumber")
def oppstate(o): return one(f"SELECT SyncedQuoteId, Amount, StageName, RLM_TermMonths__c, Legal_Entity__c, ARR__c, MRR__c, StartDate__c, RLM_EndDate__c, Billing_Frequency__c, Location_count__c FROM Opportunity WHERE Id = '{o}'")
def olis(o): return [(x["Product2"]["ProductCode"], x["Quantity"], x["TotalPrice"], x.get("RLM_TermMonths__c"), x.get("Legal_Entity__c"), x.get("ARR__c")) for x in q(f"SELECT Product2.ProductCode, Quantity, TotalPrice, RLM_TermMonths__c, Legal_Entity__c, ARR__c FROM OpportunityLineItem WHERE OpportunityId = '{o}'")]

print("\n===== MR-118 Quote auto-sync to opportunity")
O = opp(f"QA TEST MR-118 {S}", 5000)
Q1 = quote(O, "QA TEST MR-118 Q1")
time.sleep(5); s = oppstate(O)
check("MR-118 T1a / 1.7 before submit", s.get("SyncedQuoteId") is None and s.get("Amount") == 5000, f"synced={s.get('SyncedQuoteId')} amount={s.get('Amount')}")
e = update("Quote", Q1, {"Status": "In Review"}); time.sleep(15); s = oppstate(O); qt = one(f"SELECT TotalPrice FROM Quote WHERE Id = '{Q1}'")
check("MR-118 T1b / 1.1 + 1.3 submit syncs first quote", s.get("SyncedQuoteId") == Q1 and ("MB-ULT", 2.0) in [(a, b) for a, b, *_ in olis(O)] and s.get("Amount") == qt.get("TotalPrice"),
      f"err={e} synced={'Q1' if s.get('SyncedQuoteId') == Q1 else s.get('SyncedQuoteId')} products={olis(O)} amount={s.get('Amount')} quote total={qt.get('TotalPrice')}")
Q2 = quote(O, "QA TEST MR-118 Q2", 3)
e = update("Quote", Q2, {"Status": "In Review"}); time.sleep(15); s = oppstate(O)
check("MR-118 T2 second submitted quote not synced", s.get("SyncedQuoteId") == Q1, f"err={e} synced={'Q1' if s.get('SyncedQuoteId') == Q1 else ('Q2' if s.get('SyncedQuoteId') == Q2 else s.get('SyncedQuoteId'))}")
e = update("Opportunity", O, {"SyncedQuoteId": Q2}); time.sleep(10); s = oppstate(O)
check("MR-118 T3 / 1.2 Start Sync on Q2 switches products", s.get("SyncedQuoteId") == Q2 and [b for a, b, *_ in olis(O)] == [3.0], f"err={e} products={olis(O)}")
e = update("Quote", Q2, {"RLM_TermMonths__c": 36}); time.sleep(15); s = oppstate(O)
check("MR-118 T4 / 1.4 Mindbody fields sync (header)", s.get("RLM_TermMonths__c") == 36 and bool(s.get("Legal_Entity__c")) and s.get("ARR__c") not in (None, 0),
      f"err={e} opp term={s.get('RLM_TermMonths__c')} legal entity={s.get('Legal_Entity__c')} ARR={s.get('ARR__c')} MRR={s.get('MRR__c')} start={s.get('StartDate__c')} end={s.get('RLM_EndDate__c')} freq={s.get('Billing_Frequency__c')} locations={s.get('Location_count__c')}")
check("MR-118 1.4 Mindbody fields sync (opportunity products)", all(x[3] and x[4] for x in olis(O)), f"products (code, qty, total, term, legal entity, ARR)={olis(O)}")
i, e = create("OpportunityLineItem", {"OpportunityId": O, "PricebookEntryId": PBE["Id"], "Quantity": 1, "UnitPrice": PBE["UnitPrice"]})
check("MR-118 T5 / 1.5 product added directly on the opportunity is blocked", i is None, f"created={i} message={e}")
if i: rest("DELETE", f"/sobjects/OpportunityLineItem/{i}")
e = update("Opportunity", O, {"StageName": "Closed Won"}); s = oppstate(O)
check("MR-118 1.6 Closed Won blocked while synced quote not approved", s.get("StageName") != "Closed Won" and e is not None, f"message={e}")

def setq(i, status, approved=False):
    rec = {"Status": status}
    if approved: rec["RLM_Approval_Status__c"] = "Approved"
    e = update("Quote", i, rec); time.sleep(4); return e
def statuses(m): return {k: one(f"SELECT Status FROM Quote WHERE Id = '{v}'").get("Status") for k, v in m.items()}
def four(label):
    o = opp(f"QA TEST MR-119 {label} {S}")
    qs = {"synced Presented": quote(o, f"{label} synced"), "Draft": quote(o, f"{label} draft"), "In Review": quote(o, f"{label} review"), "Presented not synced": quote(o, f"{label} presented")}
    e1 = setq(qs["synced Presented"], "In Review"); time.sleep(10)
    e2 = setq(qs["synced Presented"], "Presented", approved=True)
    e3 = setq(qs["In Review"], "In Review"); e4 = setq(qs["Presented not synced"], "Presented")
    s = oppstate(o); print(label, "setup errors", [x for x in (e1, e2, e3, e4) if x], "synced ok", s.get("SyncedQuoteId") == qs["synced Presented"], "statuses", statuses(qs))
    return o, qs
print("\n===== MR-119 Quote status when the opportunity closes")
OW, QW = four("WON")
e = update("Opportunity", OW, {"StageName": "Closed Won"}); time.sleep(15); st = statuses(QW)
check("MR-119 T1 Closed Won", st == {"synced Presented": "Accepted", "Draft": "Voided", "In Review": "Voided", "Presented not synced": "Denied"}, f"err={e} stage={oppstate(OW).get('StageName')} statuses={st}")
OL, QL = four("LOST")
e = update("Opportunity", OL, {"StageName": "Closed Lost"}); time.sleep(15); st = statuses(QL)
check("MR-119 T2 Closed Lost", st == {"synced Presented": "Denied", "Draft": "Voided", "In Review": "Voided", "Presented not synced": "Denied"}, f"err={e} stage={oppstate(OL).get('StageName')} statuses={st}")
O3 = opp(f"QA TEST MR-119 T3 {S}"); Q3 = quote(O3, "T3 approved only")
setq(Q3, "In Review"); time.sleep(10); setq(Q3, "Approved", approved=True)
e = update("Opportunity", O3, {"StageName": "Closed Won"}); s = oppstate(O3)
check("MR-119 T3 Closed Won blocked when synced quote Approved but not Presented", s.get("StageName") != "Closed Won", f"stage={s.get('StageName')} message={e} quote status now={one(f'SELECT Status FROM Quote WHERE Id = {chr(39)}{Q3}{chr(39)}').get('Status')}")
for k in ("Draft", "Presented not synced", "synced Presented"):
    e = update("Quote", QW[k], {"Name": "edited after close"})
    check(f"MR-119 T4 edit locked quote ({k} -> {statuses({k: QW[k]})[k]})", e is not None, f"message={e}")
e = update("Quote", QW["Presented not synced"], {"Status": "In Review"})
check("MR-119 T4 re-submit a Denied quote blocked", e is not None, f"message={e}")
e = update("Opportunity", OL, {"SyncedQuoteId": QL["Draft"]})
check("MR-119 1b.3 re-sync a Voided quote blocked", e is not None, f"message={e}")
print("\nSUMMARY"); [print(f"{r[1]}  {r[0]}") for r in RES]
print("records: account", ACC, "opps", O, OW, OL, O3, "quotes", {"Q1": qn(Q1), "Q2": qn(Q2)}, {k: qn(v) for k, v in QW.items()}, {k: qn(v) for k, v in QL.items()}, qn(Q3))
