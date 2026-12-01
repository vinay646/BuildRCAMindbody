# CREATES test data in QA: checks renewal quote 00000392 prices and the Pricing Term Count on new-business quotes after pricing option A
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
addr = {"BillingStreet": "1 Test St", "BillingCity": "Austin", "BillingState": "Texas", "BillingPostalCode": "73301", "BillingCountry": "United States",
        "ShippingStreet": "1 Test St", "ShippingCity": "Austin", "ShippingState": "Texas", "ShippingPostalCode": "73301", "ShippingCountry": "United States"}
def reprice(qid):
    r = rest("POST", "/actions/custom/apex/RepriceQuotesPST", {"inputs": [{"ids": qid}]})
    return r if not isinstance(r, list) else [x.get("isSuccess") for x in r] + [x.get("errors") for x in r if x.get("errors")]
def lines(qid): return q(f"SELECT Product2.ProductCode, SubscriptionTerm, SubscriptionTermUnit, PricingTermCount, StartDate, EndDate, ListPrice, UnitPrice, NetUnitPrice, TotalPrice FROM QuoteLineItem WHERE QuoteId = '{qid}'")
def show(ls): return [(l["Product2"]["ProductCode"], l.get("SubscriptionTerm"), l.get("PricingTermCount"), l.get("StartDate"), l.get("EndDate"), l.get("ListPrice"), l.get("NetUnitPrice"), l.get("TotalPrice")) for l in ls]
def qhead(qid): return one(f"SELECT QuoteNumber, CalculationStatus, LastPricedDate, RLM_TermMonths__c, TotalPrice, GrandTotal FROM Quote WHERE Id = '{qid}'")

print("===== A. Renewal quote 00000392 prices")
RQ = one("SELECT Id FROM Quote WHERE QuoteNumber = '00000392'")["Id"]
print("header", qhead(RQ)); ls = lines(RQ); print("lines (code, subTerm, PTC, start, end, list, net, total)", show(ls))
if any(l.get("NetUnitPrice") is None for l in ls):
    print("reprice:", reprice(RQ)); time.sleep(40); print("header after reprice", qhead(RQ)); ls = lines(RQ); print("lines after reprice", show(ls))
check("Renewal quote priced (net price on every line)", all(l.get("NetUnitPrice") is not None for l in ls), f"nets={[l.get('NetUnitPrice') for l in ls]}")
check("Renewal lines keep their own 6-month term", all(l.get("PricingTermCount") == 6 for l in ls), f"PTC={[l.get('PricingTermCount') for l in ls]}")

PBE = one(f"SELECT Id, Product2Id, UnitPrice FROM PricebookEntry WHERE Product2.ProductCode = 'MB-ACC' AND Pricebook2Id = '{PB}' AND CurrencyIsoCode = 'USD' AND IsActive = true AND ProductSellingModel.Name = 'Term Monthly' LIMIT 1")
def newquote(name, term):
    o, e = create("Opportunity", {"Name": f"QA TEST PTC {name} {S}", "AccountId": ACC, "StageName": "Prospecting", "CloseDate": D, "Pricebook2Id": PB, "CurrencyIsoCode": "USD"})
    qid, e2 = create("Quote", {"Name": f"QA TEST PTC {name}", "OpportunityId": o, "Pricebook2Id": PB, "RLM_TermMonths__c": term, "StartDate": D, **addr})
    print("quote", name, qid, e or "", e2 or ""); return qid
def addline(qid):
    li, e = create("QuoteLineItem", {"QuoteId": qid, "Product2Id": PBE["Product2Id"], "PricebookEntryId": PBE["Id"], "Quantity": 1, "UnitPrice": PBE["UnitPrice"], "BillingFrequency": "Monthly"})
    print("line", li, e or ""); return li

print("\n===== B1. New quote, Term 12, Accelerate line")
Q1 = newquote("B1", 12); addline(Q1); time.sleep(5); print("reprice:", reprice(Q1)); time.sleep(40)
ls = lines(Q1); print(qhead(Q1), show(ls))
check("B1 new line gets Subscription Term 12 and Pricing Term Count 12", ls and ls[0].get("SubscriptionTerm") == 12 and ls[0].get("PricingTermCount") == 12, f"{show(ls)}")

print("\n===== B2. Same quote, Term 12 -> 24")
e = update("Quote", Q1, {"RLM_TermMonths__c": 24}); time.sleep(60)
ls = lines(Q1); print("err", e, qhead(Q1), show(ls))
check("B2 term change 12 -> 24 reaches the line and pricing", ls and ls[0].get("SubscriptionTerm") == 24 and ls[0].get("PricingTermCount") == 24, f"{show(ls)}")

print("\n===== B3. Quote with Term 24, line added afterwards (line editor case)")
Q3 = newquote("B3", 24); time.sleep(3); addline(Q3); time.sleep(5); print("reprice:", reprice(Q3)); time.sleep(40)
ls = lines(Q3); print(qhead(Q3), show(ls))
check("B3 line added later gets Subscription Term 24 and Pricing Term Count 24", ls and ls[0].get("SubscriptionTerm") == 24 and ls[0].get("PricingTermCount") == 24, f"{show(ls)}")

print("\nSUMMARY"); [print(f"{r[1]}  {r[0]}") for r in RES]
print("quotes", qn(Q1), qn(Q3))
