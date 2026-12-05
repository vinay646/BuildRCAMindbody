#!/usr/bin/env python3
"""CHANGES the org: renames the original dunning step groups to '... (original)', closes the two previous test plans, starts a fresh Medium
test plan (nothing owed) and reports which groups/steps the orchestration used. Undo: rename the groups back."""
import json, subprocess, os, time, datetime
API = f"/services/data/v{os.environ.get('ORG_API','62.0')}"
def rest(m, p, b=None):
    a = ["sf", "api", "request", "rest", API + p, "--method", m, "--target-org", "target"] + (["--body", json.dumps(b)] if b is not None else [])
    out = subprocess.run(a, capture_output=True, text=True).stdout.strip()
    try: return json.loads(out) if out else {}
    except Exception: return {"raw": out[:300]}
def q(s): return [{k: v for k, v in x.items() if k != "attributes"} for x in json.loads(subprocess.run(["sf", "data", "query", "--query", s, "--target-org", "target", "--json"], capture_output=True, text=True).stdout).get("result", {}).get("records", [])]
for gid, name in (("13oi80000001zZJAAY", "Low and Medium Risk Accounts (original)"), ("13oi80000001zZKAAY", "High Risk Accounts (original)")):
    print("RENAME", gid, name, rest("PATCH", f"/sobjects/FulfillmentStepDefinitionGroup/{gid}", {"Name": name}) or "ok")
for pid in ("1Eui80000000loXCAQ", "1Eui80000000lq9CAA"):
    print("CLOSE_TEST_PLAN", pid, rest("PATCH", f"/sobjects/CollectionPlan/{pid}", {"IsClosed": True}) or "ok")
a = q("SELECT Id FROM Account WHERE Name = 'QA LOC 12050411 Corporate'")[0]["Id"]; c = q(f"SELECT Id FROM Contact WHERE AccountId = '{a}' LIMIT 1")[0]["Id"]
due = (datetime.date.today() - datetime.timedelta(days=31)).isoformat()
p = rest("POST", "/sobjects/CollectionPlan", {"AccountId": a, "ContactId": c, "Duedate": due, "OverdueRiskIndicator": "Medium", "UsageType": "Billing"}); pid = p.get("id"); print("PLAN", p)
r = rest("POST", "/actions/standard/orchestrateTransaction", {"inputs": [{"transactionId": pid, "orchestrationType": "Billing"}]}); print("ORCH", json.dumps([{k: x.get(k) for k in ("isSuccess", "outputValues", "errors")} for x in r]) if isinstance(r, list) else r)
time.sleep(150)
fp = q(f"SELECT Id, Name, State FROM FulfillmentPlan WHERE SourceIdentifier = '{pid}'"); print("ORCHPLAN", fp)
if fp:
    for s in q(f"SELECT Name, StepType, State, ExecutionMessage, FlowDefinitionName, FulfillmentStepDefinition.StepDefinitionGroup.Name, AssignedTo.Name FROM FulfillmentStep WHERE FulfillmentPlanId = '{fp[0]['Id']}' ORDER BY CreatedDate"):
        print("STEP", "|", s["FulfillmentStepDefinition"]["StepDefinitionGroup"]["Name"], "|", s["Name"], "|", s["StepType"], "|", s["State"], "|", s.get("FlowDefinitionName"), "|", (s.get("ExecutionMessage") or "")[:160], "|", (s.get("AssignedTo") or {}).get("Name"))
print("QUEUE_TASKS", q("SELECT Subject, What.Name, Owner.Name FROM Task WHERE Owner.Name IN ('Collections - Standard','Collections - High Risk','DRO Fallout') AND CreatedDate = TODAY"))
