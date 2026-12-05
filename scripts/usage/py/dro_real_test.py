#!/usr/bin/env python3
"""CREATES QA test data: two collection plans (Medium, High) on the QA LOC test accounts with nothing owed and a due date 31 days ago,
starts Billing orchestration for each, then reports every step's state and message, and tasks created. No dunning email should be sent
(nothing owed)."""
import json, subprocess, os, time, datetime
API = f"/services/data/v{os.environ.get('ORG_API','62.0')}"
def rest(m, p, b=None):
    a = ["sf", "api", "request", "rest", API + p, "--method", m, "--target-org", "target"] + (["--body", json.dumps(b)] if b is not None else [])
    out = subprocess.run(a, capture_output=True, text=True).stdout.strip()
    try: return json.loads(out) if out else {}
    except Exception: return {"raw": out[:300]}
def q(s): return [{k: v for k, v in x.items() if k != "attributes"} for x in json.loads(subprocess.run(["sf", "data", "query", "--query", s, "--target-org", "target", "--json"], capture_output=True, text=True).stdout).get("result", {}).get("records", [])]
due = (datetime.date.today() - datetime.timedelta(days=31)).isoformat()
plans = []
for acc_name, risk in (("QA LOC 12050411 Corporate", "Medium"), ("QA LOC 12050411 Region", "High")):
    a = q(f"SELECT Id FROM Account WHERE Name = '{acc_name}'")[0]["Id"]
    ex = q(f"SELECT Id FROM CollectionPlan WHERE AccountId = '{a}' AND IsClosed = false AND OverdueRiskIndicator = '{risk}' LIMIT 1")
    if ex: print("PLAN reuse", risk, ex[0]["Id"]); plans.append((risk, ex[0]["Id"])); continue
    cc = q(f"SELECT Id FROM Contact WHERE AccountId = '{a}' AND LastName LIKE 'Dunning Test%' LIMIT 1")
    if cc: c = cc[0]["Id"]
    else:
        r = rest("POST", "/sobjects/Contact", {"LastName": f"Dunning Test {risk}", "AccountId": a, "Email": "dunning.test@example.com"})
        c = r.get("id") if isinstance(r, dict) else None
        if not c: print("CONTACT_ERR", risk, r); c = (q(f"SELECT Id FROM Contact WHERE AccountId = '{a}' LIMIT 1") or q("SELECT Id FROM Contact WHERE LastName LIKE 'Dunning Test%' LIMIT 1"))[0]["Id"]
    p = rest("POST", "/sobjects/CollectionPlan", {"AccountId": a, "ContactId": c, "Duedate": due, "OverdueRiskIndicator": risk, "UsageType": "Billing"})
    print("PLAN", risk, acc_name, p); plans.append((risk, p.get("id") if isinstance(p, dict) else None))
for risk, pid in plans:
    r = rest("POST", "/actions/standard/orchestrateTransaction", {"inputs": [{"transactionId": pid, "orchestrationType": "Billing"}]})
    print("ORCH", risk, json.dumps([{k: x.get(k) for k in ("isSuccess", "outputValues", "errors")} for x in r]) if isinstance(r, list) else r)
for wait in (90, 120):
    time.sleep(wait)
    for risk, pid in plans:
        fp = q(f"SELECT Id, Name, State FROM FulfillmentPlan WHERE SourceIdentifier = '{pid}'")
        print(f"--- after {wait}s", risk, "orchestration", fp)
        if fp:
            for s in q(f"SELECT Name, StepType, State, ExecutionMessage, FlowDefinitionName, FulfillmentStepDefinition.StepDefinitionGroup.Name, FulfillmentStepDefinition.StepDefinitionGroup.Id, AssignedTo.Name, TaskId FROM FulfillmentStep WHERE FulfillmentPlanId = '{fp[0]['Id']}' ORDER BY CreatedDate"):
                print("STEP", risk, "|", s["FulfillmentStepDefinition"]["StepDefinitionGroup"]["Name"], "|", s["Name"], "|", s["StepType"], "|", s["State"], "|", (s.get("ExecutionMessage") or "")[:160], "|", (s.get("AssignedTo") or {}).get("Name"), "| task", s.get("TaskId"))
print("FALLOUT_TASKS", q("SELECT Subject, What.Name, Owner.Name FROM Task WHERE Owner.Name = 'DRO Fallout' AND CreatedDate = TODAY"))
print("QUEUE_TASKS", q("SELECT Subject, What.Name, Owner.Name FROM Task WHERE Owner.Name IN ('Collections - Standard','Collections - High Risk') AND CreatedDate = TODAY"))
print("PLANS", [p for _, p in plans])
