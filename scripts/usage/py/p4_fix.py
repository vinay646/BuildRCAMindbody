#!/usr/bin/env python3
"""CHANGES the org: Phase 4 fixes – queue assignment on manual steps (with allocation type), decision step + dependencies, unlink original workspace groups (curl DELETE)."""
import json, subprocess, os
API = f"/services/data/v{os.environ.get('ORG_API','62.0')}"
def http(m, p, b=None):
    if m == "DELETE":
        o, i = p.split("/")[2], p.split("/")[3]
        r = json.loads(subprocess.run(["sf", "data", "delete", "record", "--sobject", o, "--record-id", i, "--target-org", "target", "--json"], capture_output=True, text=True).stdout or "{}")
        return ("204" if r.get("status") == 0 else "400"), str(r.get("message", ""))[:300]
    a = ["sf", "api", "request", "rest", API + p, "--method", m, "--target-org", "target"] + (["--body", json.dumps(b)] if b is not None else [])
    out = subprocess.run(a, capture_output=True, text=True).stdout.strip()
    try: j = json.loads(out) if out else {}
    except Exception: return "500", out[:300]
    if isinstance(j, list) and j and j[0].get("errorCode"): return "400", out[:300]
    return "200", out[:300]
def q(s): return [{k: v for k, v in x.items() if k != "attributes"} for x in json.loads(subprocess.run(["sf", "data", "query", "--query", s, "--target-org", "target", "--json"], capture_output=True, text=True).stdout).get("result", {}).get("records", [])]
CLONE, ORIG, LOWMED, HIGH = "16hi80000007hg9AAA", "16hi80000007XVVAA2", "13oi8000000213FAAQ", "13oi8000000213GAAQ"
Q = {g["Name"]: g["Id"] for g in q("SELECT Id, Name FROM Group WHERE Type = 'Queue' AND Name LIKE 'Collections%'")}
def assign(step_id, queue):
    for alloc in ("LeastLoaded", "RoundRobin", "ContextBased"):
        c, b = http("PATCH", f"/sobjects/FulfillmentStepDefinition/{step_id}", {"AssignedToId": Q[queue], "TaskAllocationType": alloc})
        if c.startswith("2"): return f"ok ({alloc})"
        last = b
    return "FAILED " + last
for s in q(f"SELECT Id, Name, StepDefinitionGroupId FROM FulfillmentStepDefinition WHERE StepType = 'ManualTask' AND StepDefinitionGroupId IN ('{LOWMED}','{HIGH}')"):
    print("MANUAL", s["Name"], assign(s["Id"], "Collections - High Risk" if s["StepDefinitionGroupId"] == HIGH else "Collections - Standard"))
steps = {(s["Name"], s["StepDefinitionGroupId"]): s for s in q(f"SELECT Id, Name, StepDefinitionGroupId, StepType, Scope, UsageType, CustomConfigParameter FROM FulfillmentStepDefinition WHERE StepDefinitionGroupId = '{LOWMED}'")}
d45 = steps.get(("45 Days Overdue", LOWMED)); fin = next((s for s in steps.values() if s["StepType"] == "AutoTask" and (s["CustomConfigParameter"] or "") == q("SELECT Id FROM EmailTemplate WHERE DeveloperName = 'MB_Dunning_Final_Notice'")[0]["Id"]), None)
dep0 = q(f"SELECT DependencyScope, PropagateStateToDependentStep FROM FulfillmentStepDependencyDef WHERE FulfillmentStepDefinition.StepDefinitionGroupId = '{LOWMED}' LIMIT 1")
def dep(child, parent, name):
    if q(f"SELECT Id FROM FulfillmentStepDependencyDef WHERE FulfillmentStepDefinitionId = '{child}' AND DependsOnStepDefinitionId = '{parent}'"): return "exists"
    r = {"Name": name, "FulfillmentStepDefinitionId": child, "DependsOnStepDefinitionId": parent}
    for k in ("DependencyScope", "PropagateStateToDependentStep"):
        if dep0 and dep0[0].get(k): r[k] = dep0[0][k]
    return http("POST", "/sobjects/FulfillmentStepDependencyDef", r)
if d45 and fin: print("DEP_45_AFTER_FINAL", dep(d45["Id"], fin["Id"], "45 Days Overdue after Final notice"))
dec = steps.get(("Collections decision", LOWMED))
if not dec and d45:
    base = next(s for s in steps.values() if s["StepType"] == "ManualTask")
    for alloc in ("LeastLoaded", "RoundRobin", "ContextBased"):
        c, b = http("POST", "/sobjects/FulfillmentStepDefinition", {"Name": "Collections decision", "StepDefinitionGroupId": LOWMED, "StepType": "ManualTask", "Scope": base["Scope"], "UsageType": base["UsageType"],
                    "AssignedToId": Q["Collections - Standard"], "TaskAllocationType": alloc, "Description": "Specialist chooses: extend, suspend billing, write off, or external agency."})
        print("DECISION_STEP", alloc, c, b)
        if c.startswith("2"): dec = {"Id": json.loads(b)["id"]}; break
if dec and d45: print("DECISION_DEP", dep(dec["Id"], d45["Id"], "Collections decision after 45 Days Overdue"))
items = q(f"SELECT Id, FulfillmentStepDefinitionGroupId FROM FulfillmentWorkspaceItem WHERE FulfillmentWorkspaceId = '{ORIG}'")
print("BACKUP_ORIG_ITEMS", json.dumps(items))
for it in items: print("UNLINK_ORIG", it["Id"], http("DELETE", f"/sobjects/FulfillmentWorkspaceItem/{it['Id']}"))
print("AFTER", json.dumps([f"{x['FulfillmentWorkspace']['Name']} > {x['FulfillmentStepDefinitionGroup']['Name']}" for x in q(f"SELECT FulfillmentWorkspace.Name, FulfillmentStepDefinitionGroup.Name FROM FulfillmentWorkspaceItem WHERE FulfillmentWorkspaceId IN ('{CLONE}','{ORIG}')")]))
print("MANUAL_NOW", json.dumps(q(f"SELECT Name, StepDefinitionGroup.Name, AssignedTo.Name, TaskAllocationType FROM FulfillmentStepDefinition WHERE StepType = 'ManualTask' AND StepDefinitionGroupId IN ('{LOWMED}','{HIGH}')")))
