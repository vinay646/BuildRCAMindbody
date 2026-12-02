# CREATES test data in QA ("QA TEST LOC" opportunities/quotes) on the SFS Test Region Account hierarchy and tests the location count flows
import json, subprocess, time, datetime, os
API = f"/services/data/v{os.environ.get('ORG_API','62.0')}"; D = datetime.date.today().isoformat(); RES = []
def sf(*a):
    r = subprocess.run(["sf", *a, "--target-org", "target", "--json"], capture_output=True, text=True)
    try: return json.loads(r.stdout)
    except Exception: return {}
def q(s): return [{k: v for k, v in x.items() if k != "attributes"} for x in sf("data", "query", "--query", s).get("result", {}).get("records", [])]
def one(s): r = q(s); return r[0] if r else {}
def rest(m, p, b=None):
    a = ["api", "request", "rest", API + p, "--method", m] + (["--body", json.dumps(b)] if b is not None else [])
    r = subprocess.run(["sf", *a, "--target-org", "target"], capture_output=True, text=True)
    try: return json.loads(r.stdout) if r.stdout.strip() else {}
    except Exception: return {"raw": r.stdout[:200]}
def create(o, rec): r = rest("POST", f"/sobjects/{o}", rec); return (r.get("id"), None) if isinstance(r, dict) and r.get("id") else (None, str(r)[:250])
def update(o, i, rec): r = rest("PATCH", f"/sobjects/{o}/{i}", rec); return None if not r else str(r)[:250]
def check(t, ok, d): RES.append((t, ok)); print(f"{t}: {'PASS' if ok else 'FAIL'} - {d}", flush=True)

cand = q("SELECT Contract.AccountId aid FROM AssetContractRelationship WHERE Contract.Status = 'Activated' AND Contract.StartDate <= TODAY AND Contract.EndDate >= TODAY AND Asset.Product2.ProductCode IN ('MB-ACC','MB-STR','MB-ULT') GROUP BY Contract.AccountId LIMIT 20")
acc = {}
for c in cand:
    a = one(f"SELECT Id, Name, Root_Account__c, Region__c FROM Account WHERE Id = '{c['aid']}'")
    if one(f"SELECT Id FROM Opportunity WHERE AccountId = '{a['Id']}' AND Pricebook2Id != null LIMIT 1"): acc = a; break
print("candidates", len(cand))
root = acc.get("Root_Account__c") or acc["Id"]
ids = [root] + [a["Id"] for a in q(f"SELECT Id FROM Account WHERE Root_Account__c = '{root}'")]
idl = ",".join(f"'{i}'" for i in ids)
def expected(codes):
    rel = q(f"SELECT Asset.Product2.ProductCode, Asset.CurrentQuantity FROM AssetContractRelationship WHERE Contract.AccountId IN ({idl}) AND Contract.Status = 'Activated' AND Contract.StartDate <= TODAY AND Contract.EndDate >= TODAY")
    return sum((r["Asset"]["CurrentQuantity"] or 0) for r in rel if r["Asset"]["Product2"]["ProductCode"] in codes)
exp3, exp4 = expected(("MB-STR", "MB-ACC", "MB-ULT")), expected(("MB-STR", "MB-ACC", "MB-ULT", "MB-ENT"))
print("hierarchy", acc["Name"], "accounts", len(ids), "expected count (STR/ACC/ULT)", exp3, "with Enterprise", exp4)
PB = one(f"SELECT Pricebook2Id FROM Opportunity WHERE AccountId = '{acc['Id']}' AND Pricebook2Id != null LIMIT 1").get("Pricebook2Id")
o, e = create("Opportunity", {"Name": "QA TEST LOC opp", "AccountId": acc["Id"], "StageName": "Prospecting", "CloseDate": D, "Pricebook2Id": PB, "CurrencyIsoCode": "USD"})
print("opp", o, e or ""); time.sleep(15)
s = one(f"SELECT Location_count__c, Recal__c FROM Opportunity WHERE Id = '{o}'")
check("T1 new opportunity gets the hierarchy location count", s.get("Location_count__c") == exp3, f"opp={s.get('Location_count__c')} expected={exp3} (with Enterprise {exp4}) recal={s.get('Recal__c')}")
q1, _ = create("Quote", {"Name": "QA TEST LOC synced", "OpportunityId": o, "Pricebook2Id": PB}); q2, _ = create("Quote", {"Name": "QA TEST LOC other", "OpportunityId": o, "Pricebook2Id": PB})
time.sleep(5); print("quotes at create", [one(f"SELECT QuoteNumber, Location_count__c FROM Quote WHERE Id = '{x}'") for x in (q1, q2)])
update("Opportunity", o, {"SyncedQuoteId": q1}); time.sleep(5)
update("Opportunity", o, {"Location_count__c": exp3 + 7}); time.sleep(8)
print("after manual change to", exp3 + 7, "quotes:", [one(f"SELECT Location_count__c FROM Quote WHERE Id = '{x}'").get("Location_count__c") for x in (q1, q2)])
update("Opportunity", o, {"Recal__c": True}); time.sleep(20)
s = one(f"SELECT Location_count__c, Recal__c, Show_Banner_Message__c FROM Opportunity WHERE Id = '{o}'")
check("T2 Recalculate restores the count on the opportunity", s.get("Location_count__c") == exp3, f"opp={s.get('Location_count__c')} recal={s.get('Recal__c')} banner={s.get('Show_Banner_Message__c')}")
c1 = one(f"SELECT Location_count__c FROM Quote WHERE Id = '{q1}'").get("Location_count__c"); c2 = one(f"SELECT Location_count__c FROM Quote WHERE Id = '{q2}'").get("Location_count__c")
check("T3 non-synced quote follows the opportunity count", c2 == s.get("Location_count__c"), f"quote={c2} opp={s.get('Location_count__c')}")
check("T4 synced quote follows the opportunity count", c1 == s.get("Location_count__c"), f"synced quote={c1} opp={s.get('Location_count__c')}")
update("Quote", q1, {"Name": "QA TEST LOC synced (saved)"}); time.sleep(10)
s2 = one(f"SELECT Location_count__c FROM Opportunity WHERE Id = '{o}'")
check("T5 saving the synced quote keeps the opportunity count", s2.get("Location_count__c") == s.get("Location_count__c"), f"opp before={s.get('Location_count__c')} after quote save={s2.get('Location_count__c')} (synced quote count {c1})")
a = one(f"SELECT Id, Name FROM Asset WHERE AccountId IN ({idl}) AND Product2.ProductCode IN ('MB-ACC','MB-STR','MB-ULT') LIMIT 1") or one(f"SELECT Id, Name FROM Asset WHERE AccountId IN ({idl}) LIMIT 1")
update("Opportunity", o, {"Location_count__c": exp3 + 7}); time.sleep(3)
e = update("Asset", a["Id"], {"Description": f"QA loc test {D}"}); time.sleep(25)
s3 = one(f"SELECT Location_count__c, Recal__c FROM Opportunity WHERE Id = '{o}'")
check("T6 an asset change recalculates open opportunities in the hierarchy", s3.get("Location_count__c") == exp3, f"asset save error={e} opp={s3.get('Location_count__c')} recal={s3.get('Recal__c')}")
print("\nSUMMARY"); [print(("PASS " if ok else "FAIL ") + t) for t, ok in RES]
print("records: opp", o, "quotes", [one(f"SELECT QuoteNumber FROM Quote WHERE Id = '{x}'").get("QuoteNumber") for x in (q1, q2)])
