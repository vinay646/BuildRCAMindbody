# CREATES test data in QA (names start "QA TEST MR-118/119 R2"): developer test cases (MR-165, MR-166) and our ticket test cases for MR-118 / MR-119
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
ACC, err = create("Account", {"Name": f"QA TEST MR-118 R2 {S}", "Account_Level__c": "Corporate", "Vertical__c": vert, "Region__c": "NA", "CurrencyIsoCode": "USD", **addr})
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


def qline(qid): return one(f"SELECT Id, SubscriptionTerm, StartDate, EndDate, LegalEntity.Name, BillingFrequency, Location_count__c, ARR__c, MRR__c FROM QuoteLineItem WHERE QuoteId = '{qid}' LIMIT 1")
def oli(o): return one(f"SELECT RLM_TermMonths__c, Start_Date__c, RLM_EndDate__c, Legal_Entity__c, Billing_Frequency__c, Location_count__c, ARR__c, MRR__c, Quantity FROM OpportunityLineItem WHERE OpportunityId = '{o}' LIMIT 1")
def qhead(qid): return one(f"SELECT RLM_TermMonths__c, StartDate, RLM_EndDate__c, Billing_Frequency__c, Location_count__c, ARR__c, MRR__c, TotalPrice FROM Quote WHERE Id = '{qid}'")
def setq(i, rec): e = update("Quote", i, rec); time.sleep(5); return e
def stat(i): return one(f"SELECT Status, RLM_Approval_Status__c FROM Quote WHERE Id = '{i}'")

print("\n===== DEVELOPER TEST CASES - MR-165 field sync")
O = opp(f"QA TEST MR-118 R2 sync {S}", 5000); Q = quote(O, "R2 sync")
setq(Q, {"Status": "In Review"}); time.sleep(12)
h, s, l, p = qhead(Q), oppstate(O), qline(Q), oli(O)
pairs = [("Term (Months)", h.get("RLM_TermMonths__c"), s.get("RLM_TermMonths__c")), ("Start Date", h.get("StartDate"), s.get("StartDate__c")), ("End Date", h.get("RLM_EndDate__c"), s.get("RLM_EndDate__c")),
         ("Billing Frequency", h.get("Billing_Frequency__c"), s.get("Billing_Frequency__c")), ("Location Count", h.get("Location_count__c"), s.get("Location_count__c")), ("ARR", h.get("ARR__c"), s.get("ARR__c")), ("MRR", h.get("MRR__c"), s.get("MRR__c"))]
for n, a, b in pairs: check(f"DEV MR-165 header {n}", a == b and a not in (None, 0), f"quote={a} opportunity={b}")
check("DEV MR-165 header Legal Entity", bool(s.get("Legal_Entity__c")), f"opportunity={s.get('Legal_Entity__c')}")
lp = [("Term (Months)", l.get("SubscriptionTerm"), p.get("RLM_TermMonths__c")), ("Start Date", l.get("StartDate"), p.get("Start_Date__c")), ("End Date", l.get("EndDate"), p.get("RLM_EndDate__c")),
      ("Legal Entity", (l.get("LegalEntity") or {}).get("Name"), p.get("Legal_Entity__c")), ("Billing Frequency", l.get("BillingFrequency"), p.get("Billing_Frequency__c")),
      ("Location Count", l.get("Location_count__c"), p.get("Location_count__c")), ("ARR", l.get("ARR__c"), p.get("ARR__c")), ("MRR", l.get("MRR__c"), p.get("MRR__c"))]
for n, a, b in lp: check(f"DEV MR-165 line {n}", a == b and a not in (None, 0), f"quote line={a} opportunity product={b}")
nd = (datetime.date.today() + datetime.timedelta(days=7)).isoformat()
setq(Q, {"StartDate": nd, "RLM_TermMonths__c": 24}); time.sleep(12); h, s, l, p = qhead(Q), oppstate(O), qline(Q), oli(O)
check("DEV MR-165 update on synced quote reaches opportunity", s.get("StartDate__c") == nd and s.get("RLM_TermMonths__c") == 24, f"opp start={s.get('StartDate__c')} term={s.get('RLM_TermMonths__c')}")
check("DEV MR-165 update on synced quote reaches opportunity product", p.get("RLM_TermMonths__c") == l.get("SubscriptionTerm") and p.get("Start_Date__c") == l.get("StartDate"), f"line term={l.get('SubscriptionTerm')} start={l.get('StartDate')} | product term={p.get('RLM_TermMonths__c')} start={p.get('Start_Date__c')}")

print("\n===== DEVELOPER TEST CASES - MR-166 Closed Won needs an approved synced quote")
for st in ("Pending", "Rejected", "Recalled"):
    setq(Q, {"RLM_Approval_Status__c": st}); e = update("Opportunity", O, {"StageName": "Closed Won"})
    check(f"DEV MR-166 Closed Won blocked when approval = {st}", oppstate(O).get("StageName") != "Closed Won" and e is not None, f"message={e}")
setq(Q, {"RLM_Approval_Status__c": "Approved"}); setq(Q, {"Status": "Presented"})
setq(Q, {"RLM_TermMonths__c": 36}); time.sleep(10)
check("DEV MR-166 edits after approval keep syncing", oppstate(O).get("RLM_TermMonths__c") == 36, f"opp term={oppstate(O).get('RLM_TermMonths__c')}")
setq(Q, {"RLM_Approval_Status__c": "Approved"})
e = update("Opportunity", O, {"StageName": "Closed Won"}); time.sleep(20); s = oppstate(O)
check("DEV MR-166 Closed Won allowed when approval = Approved", s.get("StageName") == "Closed Won", f"stage={s.get('StageName')} message={e}")
qs = stat(Q); orders = q(f"SELECT OrderNumber, Status, QuoteId FROM Order WHERE OpportunityId = '{O}'")
check("OUR MR-119 1b.2 Accepted quote and order created from it", qs.get("Status") == "Accepted" and any(x.get("QuoteId") == Q for x in orders), f"quote status={qs.get('Status')} orders={[(x['OrderNumber'], x['Status'], x.get('QuoteId') == Q) for x in orders]}")

print("\n===== OUR TEST CASES - MR-118 rules not covered in run 1")
desc = sf("sobject", "describe", "--sobject", "Quote")["result"]["fields"]
vals = [v["value"] for f in desc if f["name"] == "Status" for v in f["picklistValues"] if v["active"]]
check("OUR MR-119 1b.4 status values", vals == ["Draft", "In Review", "Approved", "Presented", "Accepted", "Denied", "Voided"], f"values={vals}")
PBUK = one("SELECT Id FROM Pricebook2 WHERE Name LIKE 'United Kingdom%' AND IsActive = true LIMIT 1").get("Id")
i, e = create("Opportunity", {"Name": f"QA TEST MR-118 R2 currency {S}", "AccountId": ACC, "StageName": "Prospecting", "CloseDate": D, "Pricebook2Id": PBUK, "CurrencyIsoCode": "GBP"})
check("OUR MR-118 1.9 NA account with UK price book / GBP blocked", i is None, f"created={i} message={e}")
O2 = opp(f"QA TEST MR-118 R2 1.7 {S}", 7500); Q2 = quote(O2, "R2 draft only")
time.sleep(5); s = oppstate(O2)
check("OUR MR-118 1.7 Amount stays the estimate while no quote is submitted", s.get("Amount") == 7500 and s.get("SyncedQuoteId") is None, f"amount={s.get('Amount')} synced={s.get('SyncedQuoteId')}")

print("\n===== OUR TEST CASES - MR-119 T3 re-test")
O3 = opp(f"QA TEST MR-119 R2 T3 {S}"); Q3 = quote(O3, "R2 T3 approved only")
setq(Q3, {"Status": "In Review"}); time.sleep(10); setq(Q3, {"Status": "Approved", "RLM_Approval_Status__c": "Approved"})
e = update("Opportunity", O3, {"StageName": "Closed Won"}); s = oppstate(O3)
check("OUR MR-119 T3 Closed Won blocked when synced quote not Presented", s.get("StageName") != "Closed Won", f"stage={s.get('StageName')} message={e} quote={stat(Q3).get('Status')}")

print("\nSUMMARY"); [print(f"{r[1]}  {r[0]}") for r in RES]
print("records: quotes", qn(Q), qn(Q2), qn(Q3))
