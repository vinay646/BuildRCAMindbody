# CREATES test data in QA (names start "QA LOC <stamp>"): new 4-level hierarchy, Closed Won deals to create assets, then location count checks
import json, subprocess, time, datetime, os, re
API = f"/services/data/v{os.environ.get('ORG_API','62.0')}"
S = datetime.datetime.utcnow().strftime('%m%d%H%M'); D = datetime.date.today().isoformat()
def sf(*a):
    r = subprocess.run(["sf", *a, "--target-org", "target", "--json"], capture_output=True, text=True)
    try: return json.loads(r.stdout)
    except Exception: return {"status": 1, "message": (r.stdout + r.stderr)[:300]}
def q(s): return [{k: v for k, v in x.items() if k != "attributes"} for x in sf("data", "query", "--query", s).get("result", {}).get("records", [])]
def one(s): r = q(s); return r[0] if r else {}
def rest(m, p, b=None):
    a = ["api", "request", "rest", API + p, "--method", m, "--header", "Sforce-Duplicate-Rule-Header: allowSave=true"] + (["--body", json.dumps(b)] if b is not None else [])
    r = subprocess.run(["sf", *a, "--target-org", "target"], capture_output=True, text=True)
    try: return json.loads(r.stdout) if r.stdout.strip() else {}
    except Exception: return {"raw": r.stdout[:300]}
def create(o, rec):
    r = rest("POST", f"/sobjects/{o}", rec)
    if isinstance(r, dict) and r.get("id"): return r["id"], None
    return None, (r[0].get("message") if isinstance(r, list) and r else str(r))[:300]
def update(o, i, rec):
    r = rest("PATCH", f"/sobjects/{o}/{i}", rec)
    return None if not r else (r[0].get("message") if isinstance(r, list) and r else str(r))[:300]
RES = []
def check(t, ok, d): RES.append((t, ok, d)); print(f"CHECK {t}: {'PASS' if ok else 'FAIL'} - {d}", flush=True)

AF = {f["name"]: f for f in sf("sobject", "describe", "--sobject", "Account").get("result", {}).get("fields", [])}
def fld(*pats):
    for p in pats:
        for n in AF:
            if n.endswith("__c") and re.fullmatch(p, n, re.I): return n
LEVEL = fld(r"Account_Level__c", r".*Level.*__c"); PAYER = fld(r"Payer__c", r"Payer_Type__c"); REGION = fld(r"Region__c", r"MB_Region__c"); ROOT = fld(r"Root_Account__c")
def pick(f, want):
    vals = [v["value"] for v in AF.get(f, {}).get("picklistValues", []) if v.get("active")]
    for v in vals:
        if want.lower() in v.lower(): return v
    return vals[0] if vals else None
print("fields", LEVEL, PAYER, REGION, ROOT, "| levels", [v["value"] for v in AF.get(LEVEL, {}).get("picklistValues", [])], "| payer", [v["value"] for v in AF.get(PAYER, {}).get("picklistValues", [])], "| region", [v["value"] for v in AF.get(REGION, {}).get("picklistValues", [])][:8])
addr = {"BillingStreet": "1 Test St", "BillingCity": "Austin", "BillingState": "Texas", "BillingPostalCode": "73301", "BillingCountry": "United States",
        "ShippingStreet": "1 Test St", "ShippingCity": "Austin", "ShippingState": "Texas", "ShippingPostalCode": "73301", "ShippingCountry": "United States"}
def acct(name, level, parent, payer):
    rec = {"Name": f"QA LOC {S} {name}", "CurrencyIsoCode": "USD", **addr}
    if LEVEL: rec[LEVEL] = pick(LEVEL, level)
    if PAYER: rec[PAYER] = pick(PAYER, payer)
    if REGION: rec[REGION] = pick(REGION, "NA")
    if parent: rec["ParentId"] = parent
    if "Vertical__c" in AF: rec["Vertical__c"] = pick("Vertical__c", "Fitness")
    i, e = create("Account", rec)
    print("account", name, i, e or "")
    if not i: raise SystemExit(f"STOP: account {name} not created: {e}")
    return i
corp = acct("Corporate", "Corporate", None, "Self"); reg = acct("Region", "Region", corp, "Parent"); fr = acct("Franchise", "Franchis", reg, "Parent"); loc = acct("Location", "Location", fr, "Parent")
ALL = [corp, reg, fr, loc]; time.sleep(10)
for x in q("SELECT Id, Name FROM Opportunity WHERE Name LIKE 'QA LOC %' AND AccountId = null"): print("cleanup stray opp", x["Name"], rest("DELETE", f"/sobjects/Opportunity/{x['Id']}"))
print("accounts", q(f"SELECT Name, ParentId, {ROOT + ', ' if ROOT else ''}Location_count__c FROM Account WHERE Id IN ('{corp}','{reg}','{fr}','{loc}')"))
PB = one("SELECT Id FROM Pricebook2 WHERE Name LIKE 'North America%' AND IsActive = true LIMIT 1")["Id"]
def contact(a): c, e = create("Contact", {"LastName": f"QA LOC {S} Billing", "AccountId": a, "Email": "qa.loc@example.com"}); return c
def cpa(a): c, e = create("ContactPointAddress", {"Name": "QA LOC billing", "ParentId": a, "AddressType": "Billing", "Street": "1 Test St", "City": "Austin", "State": "Texas", "PostalCode": "73301", "Country": "United States"}); return c
def reprice(qid):
    rest("POST", "/actions/custom/apex/RepriceQuotesPST", {"inputs": [{"ids": qid}]}); time.sleep(40)
    return one(f"SELECT CalculationStatus FROM Quote WHERE Id = '{qid}'").get("CalculationStatus")
def win(a, code, qty, tag):
    con = contact(a); cp = cpa(a)
    pbe = one(f"SELECT Id, Product2Id, UnitPrice FROM PricebookEntry WHERE Product2.ProductCode = '{code}' AND Pricebook2Id = '{PB}' AND CurrencyIsoCode = 'USD' AND IsActive = true AND ProductSellingModel.Name = 'Term Monthly' LIMIT 1")
    o, e = create("Opportunity", {"Name": f"QA LOC {S} deal {tag}", "AccountId": a, "StageName": "Prospecting", "CloseDate": D, "Pricebook2Id": PB, "CurrencyIsoCode": "USD"})
    rec = {"Name": f"QA LOC {S} deal {tag}", "OpportunityId": o, "Pricebook2Id": PB, "RLM_TermMonths__c": 12, "StartDate": D, "Billing_Frequency__c": "Monthly", "BillToContactId": con, **addr}
    if cp: rec.update({"Primary_Bill_To_Address__c": cp, "Primary_Ship_To_Address__c": cp})
    qid, e2 = create("Quote", rec)
    li, e3 = create("QuoteLineItem", {"QuoteId": qid, "Product2Id": pbe["Product2Id"], "PricebookEntryId": pbe["Id"], "Quantity": qty, "UnitPrice": pbe["UnitPrice"], "BillingFrequency": "Monthly", "PeriodBoundary": "Anniversary"})
    print(tag, "opp", o, e or "", "quote", qid, e2 or "", "line", li, e3 or "", "priced", reprice(qid))
    update("Quote", qid, {"Status": "In Review"}); time.sleep(10)
    update("Quote", qid, {"RLM_Approval_Status__c": "Approved", "Status": "Approved"}); time.sleep(5)
    update("Quote", qid, {"Status": "Presented"}); time.sleep(5)
    if not one(f"SELECT IsSyncing FROM Quote WHERE Id = '{qid}'").get("IsSyncing"): update("Opportunity", o, {"SyncedQuoteId": qid}); time.sleep(5)
    print(tag, "reprice", reprice(qid), one(f"SELECT Status, IsSyncing, GrandTotal FROM Quote WHERE Id = '{qid}'"))
    print(tag, "addresses", one(f"SELECT BillingStreet, ShippingStreet, Primary_Bill_To_Address__c, Primary_Ship_To_Address__c FROM Quote WHERE Id = '{qid}'"), "cpa", cp)
    OF = {f["name"]: f for f in sf("sobject", "describe", "--sobject", "Opportunity").get("result", {}).get("fields", [])}
    wr = next((n for n in OF if re.search(r"win.*reason", n, re.I)), None); won = {"StageName": "Closed Won"}
    if wr: won[wr] = next((v["value"] for v in OF[wr].get("picklistValues", []) if v.get("active")), "Other") if OF[wr].get("picklistValues") else "QA test"
    e = update("Opportunity", o, won); time.sleep(60)
    if e: raise SystemExit(f"STOP: {tag} Closed Won failed: {e}")
    od = one(f"SELECT Id, OrderNumber, Status FROM Order WHERE OpportunityId = '{o}'"); print(tag, "won", e, "order", od)
    if od and od.get("Status") != "Activated":
        time.sleep(60); od = one(f"SELECT Id, OrderNumber, Status FROM Order WHERE Id = '{od['Id']}'")
        if od.get("Status") != "Activated": print(tag, "manual activate", update("Order", od["Id"], {"Status": "Activated"})); time.sleep(60)
    if od:
        for k in range(8):
            c = q(f"SELECT Contract.ContractNumber, Contract.Status, Asset.Product2.ProductCode, Asset.CurrentQuantity FROM AssetContractRelationship WHERE Asset.AccountId = '{a}'")
            if c: break
            time.sleep(20)
        print(tag, "order", one(f"SELECT OrderNumber, Status, ContractId FROM Order WHERE Id = '{od['Id']}'"), "contract/assets", c)
    return o, qid
def counts(label):
    a = {x["Id"]: x.get("Location_count__c") for x in q(f"SELECT Id, Location_count__c FROM Account WHERE Id IN ('{corp}','{reg}','{fr}','{loc}')")}
    print(label, "account counts corp/region/franchise/location:", [a.get(i) for i in ALL]); return a

print("\n===== Deal 1: Accelerate x3 on the franchise"); win(fr, "MB-ACC", 3, "D1")
time.sleep(30); a = counts("after deal 1")
check("A1 accounts get the hierarchy count after activation (expect 3)", all(a.get(i) == 3 for i in ALL), f"corp/region/franchise/location = {[a.get(i) for i in ALL]}")
opps = {}
for nm, acc_id in (("corp", corp), ("region", reg), ("location", loc)):
    o, e = create("Opportunity", {"Name": f"QA LOC {S} new opp {nm}", "AccountId": acc_id, "StageName": "Prospecting", "CloseDate": D, "Pricebook2Id": PB, "CurrencyIsoCode": "USD"}); opps[nm] = o
time.sleep(20)
for nm, o in opps.items():
    v = one(f"SELECT Location_count__c FROM Opportunity WHERE Id = '{o}'").get("Location_count__c")
    check(f"O1 new opportunity on {nm} gets the count (expect 3)", v == 3, f"opp={v}")
o = opps["location"]
q1, e1 = create("Quote", {"Name": f"QA LOC {S} quote A", "OpportunityId": o, "Pricebook2Id": PB}); q2, e2 = create("Quote", {"Name": f"QA LOC {S} quote B", "OpportunityId": o, "Pricebook2Id": PB}); time.sleep(10)
v1 = one(f"SELECT Location_count__c FROM Quote WHERE Id = '{q1}'").get("Location_count__c"); v2 = one(f"SELECT Location_count__c FROM Quote WHERE Id = '{q2}'").get("Location_count__c")
check("Q1 new quote copies the opportunity count (expect 3)", v1 == 3 and v2 == 3, f"quote A={v1} quote B={v2} {e1 or ''}{e2 or ''}")
update("Opportunity", o, {"SyncedQuoteId": q1}); time.sleep(10)
v1 = one(f"SELECT Location_count__c, IsSyncing FROM Quote WHERE Id = '{q1}'")
check("Q2 synced quote has the count (expect 3)", v1.get("Location_count__c") == 3, f"synced quote={v1}")

print("\n===== Deal 2: Starter x2 on the region"); win(reg, "MB-STR", 2, "D2")
time.sleep(40); a = counts("after deal 2")
check("A2 accounts update after a new activation (expect 5)", all(a.get(i) == 5 for i in ALL), f"corp/region/franchise/location = {[a.get(i) for i in ALL]}")
for nm, oo in opps.items():
    s = one(f"SELECT Location_count__c, Show_Banner_Message__c FROM Opportunity WHERE Id = '{oo}'")
    check(f"O2 open opportunity on {nm} updates to 5 (or shows the banner)", s.get("Location_count__c") == 5 or s.get("Show_Banner_Message__c"), f"opp={s}")
v1 = one(f"SELECT Location_count__c FROM Quote WHERE Id = '{q1}'").get("Location_count__c"); v2 = one(f"SELECT Location_count__c FROM Quote WHERE Id = '{q2}'").get("Location_count__c")
check("Q3 synced quote follows the new count (expect 5)", v1 == 5, f"synced quote={v1}")
check("Q4 non-synced quote follows the new count (expect 5)", v2 == 5, f"quote B={v2}")
o3, e = create("Opportunity", {"Name": f"QA LOC {S} new opp after D2", "AccountId": loc, "StageName": "Prospecting", "CloseDate": D, "Pricebook2Id": PB, "CurrencyIsoCode": "USD"}); time.sleep(20)
v = one(f"SELECT Location_count__c FROM Opportunity WHERE Id = '{o3}'").get("Location_count__c")
check("O3 new opportunity after deal 2 gets 5", v == 5, f"opp={v}")
print("\nSUMMARY"); [print(("PASS " if ok else "FAIL ") + t + " | " + d) for t, ok, d in RES]
print("records: accounts", [one(f"SELECT Name FROM Account WHERE Id = '{i}'").get("Name") for i in ALL], "quotes", [one(f"SELECT QuoteNumber FROM Quote WHERE Id = '{x}'").get("QuoteNumber") for x in (q1, q2)])
