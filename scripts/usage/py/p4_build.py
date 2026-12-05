#!/usr/bin/env python3
"""CHANGES the org (Phase 4 on Deepthi's clone): rename to 'Dunning — All Accounts', link its High Risk group, point reminder steps to
MB_Dunning_Send_Reminder with the Dunning templates, route manual steps to queues, add a 'Collections decision' task after 45 days,
and unlink the original workspace's groups so new plans use only the clone. Prints a backup of everything it changes."""
import json, subprocess, os
API = f"/services/data/v{os.environ.get('ORG_API','62.0')}"
def rest(m, p, b=None):
    a = ["api", "request", "rest", API + p, "--method", m] + (["--body", json.dumps(b)] if b is not None else [])
    r = subprocess.run(["sf", *a, "--target-org", "target"], capture_output=True, text=True)
    try: return json.loads(r.stdout) if r.stdout.strip() else {}
    except Exception: return {"raw": (r.stdout + r.stderr)[:300]}
def q(s): return [{k: v for k, v in x.items() if k != "attributes"} for x in json.loads(subprocess.run(["sf", "data", "query", "--query", s, "--target-org", "target", "--json"], capture_output=True, text=True).stdout).get("result", {}).get("records", [])]
def ok(r): return "ok" if r in ({}, None) else str(r)[:300]
CLONE, ORIG = "16hi80000007hg9AAA", "16hi80000007XVVAA2"; LOWMED, HIGH = "13oi8000000213FAAQ", "13oi8000000213GAAQ"
T = {t["DeveloperName"]: t["Id"] for t in q("SELECT Id, DeveloperName FROM EmailTemplate WHERE DeveloperName LIKE 'MB_Dunning%'")}
Q = {g["Name"]: g["Id"] for g in q("SELECT Id, Name FROM Group WHERE Type = 'Queue' AND Name LIKE 'Collections%'")}
print("BACKUP_WS", json.dumps(q(f"SELECT Id, Name FROM FulfillmentWorkspace WHERE Id IN ('{CLONE}','{ORIG}')")))
print("RENAME", ok(rest("PATCH", f"/sobjects/FulfillmentWorkspace/{CLONE}", {"Name": "Dunning — All Accounts"})))
if not q(f"SELECT Id FROM FulfillmentWorkspaceItem WHERE FulfillmentWorkspaceId = '{CLONE}' AND FulfillmentStepDefinitionGroupId = '{HIGH}'"):
    print("LINK_HIGH", rest("POST", "/sobjects/FulfillmentWorkspaceItem", {"FulfillmentWorkspaceId": CLONE, "FulfillmentStepDefinitionGroupId": HIGH}))
steps = q(f"SELECT Id, Name, StepType, StepDefinitionGroupId, CustomConfigParameter, FlowDefinitionName, AssignedToId, Scope, UsageType, TaskAllocationType, ForcePlanFreezeDuringExecution, ExecuteOn, DelayOf, DelayUnit FROM FulfillmentStepDefinition WHERE StepDefinitionGroupId IN ('{LOWMED}','{HIGH}')")
print("BACKUP_STEPS", json.dumps(steps))
low_map = {"Early Reminder Email Template": "MB_Dunning_First_Overdue_Reminder", "Invoice Due Notice Email Template": "MB_Dunning_Second_Overdue_Reminder", "Suspension Notice Email Template": "MB_Dunning_Final_Notice"}
high_map = {"Early Reminder Email Template": "MB_Dunning_Pre_Due_Reminder", "Invoice Due Notice Email Template": "MB_Dunning_First_Overdue_Reminder", "Suspension Notice Email Template": "MB_Dunning_Final_Notice"}
for s in steps:
    if s["StepType"] == "AutoTask":
        m = low_map if s["StepDefinitionGroupId"] == LOWMED else high_map
        tpl = T.get(m.get(s["CustomConfigParameter"] or "", ""), s["CustomConfigParameter"])
        print("AUTOTASK", s["Name"], "|", s["CustomConfigParameter"], "->", m.get(s["CustomConfigParameter"] or ""), ok(rest("PATCH", f"/sobjects/FulfillmentStepDefinition/{s['Id']}", {"FlowDefinitionName": "MB_Dunning_Send_Reminder", "CustomConfigParameter": tpl})))
    elif s["StepType"] == "ManualTask":
        qn = "Collections - High Risk" if s["StepDefinitionGroupId"] == HIGH else "Collections - Standard"
        print("MANUAL", s["Name"], "->", qn, ok(rest("PATCH", f"/sobjects/FulfillmentStepDefinition/{s['Id']}", {"AssignedToId": Q[qn]})))
# Collections decision task after 45 Days Overdue (Low/Medium group)
d45 = next((s for s in steps if s["Name"] == "45 Days Overdue" and s["StepDefinitionGroupId"] == LOWMED), None)
tmpl = next((s for s in steps if s["StepType"] == "ManualTask" and s["StepDefinitionGroupId"] == LOWMED), None)
if d45 and tmpl and not q(f"SELECT Id FROM FulfillmentStepDefinition WHERE StepDefinitionGroupId = '{LOWMED}' AND Name = 'Collections decision'"):
    rec = {"Name": "Collections decision", "StepDefinitionGroupId": LOWMED, "StepType": "ManualTask", "AssignedToId": Q["Collections - Standard"],
           "Description": "Specialist chooses: extend, suspend billing, write off, or external agency."}
    for k in ("Scope", "UsageType", "TaskAllocationType", "ForcePlanFreezeDuringExecution"):
        if tmpl.get(k): rec[k] = tmpl[k]
    r = rest("POST", "/sobjects/FulfillmentStepDefinition", rec); print("DECISION_STEP", r)
    dep = q("SELECT DependencyScope, PropagateStateToDependentStep FROM FulfillmentStepDependencyDef WHERE FulfillmentStepDefinition.StepDefinitionGroupId = '13oi8000000213FAAQ' LIMIT 1")
    if isinstance(r, dict) and r.get("id"):
        drec = {"FulfillmentStepDefinitionId": r["id"], "DependsOnStepDefinitionId": d45["Id"]}
        if dep:
            for k in ("DependencyScope", "PropagateStateToDependentStep"):
                if dep[0].get(k): drec[k] = dep[0][k]
        print("DECISION_DEP", rest("POST", "/sobjects/FulfillmentStepDependencyDef", drec))
# 45 Days Overdue depends on the final notice (if not yet)
fin = [s for s in steps if s["StepDefinitionGroupId"] == LOWMED and s["StepType"] == "AutoTask" and s["CustomConfigParameter"] == "Suspension Notice Email Template"]
if d45 and fin and not q(f"SELECT Id FROM FulfillmentStepDependencyDef WHERE FulfillmentStepDefinitionId = '{d45['Id']}'"):
    dep = q("SELECT DependencyScope, PropagateStateToDependentStep FROM FulfillmentStepDependencyDef WHERE FulfillmentStepDefinition.StepDefinitionGroupId = '13oi8000000213FAAQ' LIMIT 1")
    drec = {"FulfillmentStepDefinitionId": d45["Id"], "DependsOnStepDefinitionId": fin[0]["Id"]}
    if dep:
        for k in ("DependencyScope", "PropagateStateToDependentStep"):
            if dep[0].get(k): drec[k] = dep[0][k]
    print("DEP_45", rest("POST", "/sobjects/FulfillmentStepDependencyDef", drec))
# stop the original workspace for new plans: unlink its groups (backup printed)
items = q(f"SELECT Id, FulfillmentWorkspaceId, FulfillmentStepDefinitionGroupId, ShowOrder FROM FulfillmentWorkspaceItem WHERE FulfillmentWorkspaceId = '{ORIG}'")
print("BACKUP_ORIG_ITEMS", json.dumps(items))
for it in items: print("UNLINK_ORIG", it["Id"], ok(rest("DELETE", f"/sobjects/FulfillmentWorkspaceItem/{it['Id']}")))
print("AFTER_ITEMS", json.dumps(q(f"SELECT FulfillmentWorkspace.Name, FulfillmentStepDefinitionGroup.Name FROM FulfillmentWorkspaceItem WHERE FulfillmentWorkspaceId IN ('{CLONE}','{ORIG}')")))
