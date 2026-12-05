#!/usr/bin/env python3
"""CHANGES the org (Phase 4, option 2): applies the dunning changes to the ORIGINAL step groups that Billing orchestration uses.
Low & Medium: milestones -5/0/+7 become 7/14/30 days overdue, + 45 Days Overdue + Collections decision; templates First/Second/Final;
High: templates Pre-due/First/Final. All reminder steps run MB_Dunning_Send_Reminder; call tasks go to the Collections queues.
Prints a full backup of the step definitions first."""
import json, subprocess, os
API = f"/services/data/v{os.environ.get('ORG_API','62.0')}"
def http(m, p, b=None):
    a = ["sf", "api", "request", "rest", API + p, "--method", m, "--target-org", "target"] + (["--body", json.dumps(b)] if b is not None else [])
    out = subprocess.run(a, capture_output=True, text=True).stdout.strip()
    try: j = json.loads(out) if out else {}
    except Exception: return False, out[:300]
    if isinstance(j, list) and j and j[0].get("errorCode"): return False, out[:300]
    return True, j
def q(s): return [{k: v for k, v in x.items() if k != "attributes"} for x in json.loads(subprocess.run(["sf", "data", "query", "--query", s, "--target-org", "target", "--json"], capture_output=True, text=True).stdout).get("result", {}).get("records", [])]
LOWMED, HIGH = "13oi80000001zZJAAY", "13oi80000001zZKAAY"
T = {t["DeveloperName"]: t["Id"] for t in q("SELECT Id, DeveloperName FROM EmailTemplate WHERE DeveloperName LIKE 'MB_Dunning%'")}
Q = {g["Name"]: g["Id"] for g in q("SELECT Id, Name FROM Group WHERE Type = 'Queue' AND Name LIKE 'Collections%'")}
F = "Id, Name, CustomBaseExecutionDate, CustomFulfillmentScope, StepType, StepDefinitionGroupId, CustomConfigParameter, FlowDefinitionName, AssignedToId, TaskAllocationType, Scope, UsageType, ExecuteOn, DelayOf, DelayUnit, ForcePlanFreezeDuringExecution"
steps = q(f"SELECT {F} FROM FulfillmentStepDefinition WHERE StepDefinitionGroupId IN ('{LOWMED}','{HIGH}')")
print("BACKUP_STEPS", json.dumps(steps))
print("BACKUP_DEPS", json.dumps(q(f"SELECT Id, Name, FulfillmentStepDefinitionId, DependsOnStepDefinitionId FROM FulfillmentStepDependencyDef WHERE FulfillmentStepDefinition.StepDefinitionGroupId IN ('{LOWMED}','{HIGH}')")))
low_map = {"Early Reminder Email Template": "MB_Dunning_First_Overdue_Reminder", "Invoice Due Notice Email Template": "MB_Dunning_Second_Overdue_Reminder", "Suspension Notice Email Template": "MB_Dunning_Final_Notice"}
high_map = {"Early Reminder Email Template": "MB_Dunning_Pre_Due_Reminder", "Invoice Due Notice Email Template": "MB_Dunning_First_Overdue_Reminder", "Suspension Notice Email Template": "MB_Dunning_Final_Notice"}
rename = {"5 Days Before Collection Plan Due Date": ("7 Days Overdue", 7), "Collection Plan Due Date": ("14 Days Overdue", 14), "7 Days After Collection Plan Due Date": ("30 Days Overdue", 30)}
for s in steps:
    low = s["StepDefinitionGroupId"] == LOWMED
    if s["StepType"] == "AutoTask":
        m = low_map if low else high_map; key = m.get(s["CustomConfigParameter"] or "")
        if key: print("AUTOTASK", "LowMed" if low else "High", s["Name"], "->", key, http("PATCH", f"/sobjects/FulfillmentStepDefinition/{s['Id']}", {"FlowDefinitionName": "MB_Dunning_Send_Reminder", "CustomConfigParameter": T[key]})[0])
    elif s["StepType"] == "ManualTask":
        qn = "Collections - Standard" if low else "Collections - High Risk"
        print("MANUAL", "LowMed" if low else "High", s["Name"], "->", qn, http("PATCH", f"/sobjects/FulfillmentStepDefinition/{s['Id']}", {"AssignedToId": Q[qn], "TaskAllocationType": "LeastLoaded"})[0])
    elif s["StepType"] == "Milestone" and low and s["Name"] in rename:
        n, d = rename[s["Name"]]
        print("MILESTONE", s["Name"], "->", n, http("PATCH", f"/sobjects/FulfillmentStepDefinition/{s['Id']}", {"Name": n, "DelayOf": d})[0])
# 45 Days Overdue milestone + Collections decision (Low & Medium), after the final notice
low_steps = q(f"SELECT {F} FROM FulfillmentStepDefinition WHERE StepDefinitionGroupId = '{LOWMED}'")
final = next((s for s in low_steps if s["StepType"] == "AutoTask" and s["CustomConfigParameter"] == T["MB_Dunning_Final_Notice"]), None)
m30 = next((s for s in low_steps if s["Name"] == "30 Days Overdue"), None)
def make(name, rec):
    ex = next((s for s in low_steps if s["Name"] == name), None)
    if ex: return ex["Id"], "exists"
    ok, r = http("POST", "/sobjects/FulfillmentStepDefinition", rec); return (r.get("id") if ok else None), ("created" if ok else r)
def dep(child, parent, name):
    if q(f"SELECT Id FROM FulfillmentStepDependencyDef WHERE FulfillmentStepDefinitionId = '{child}' AND DependsOnStepDefinitionId = '{parent}'"): return "exists"
    return http("POST", "/sobjects/FulfillmentStepDependencyDef", {"Name": name, "FulfillmentStepDefinitionId": child, "DependsOnStepDefinitionId": parent})[0]
if m30 and final:
    m45, r = make("45 Days Overdue", {"Name": "45 Days Overdue", "StepDefinitionGroupId": LOWMED, "StepType": "Milestone", "Scope": m30["Scope"], "UsageType": m30["UsageType"], "ExecuteOn": m30["ExecuteOn"], "DelayOf": 45, "DelayUnit": m30["DelayUnit"] or "Days", "AssignedToId": m30["AssignedToId"],
        **{k: m30[k] for k in ("CustomBaseExecutionDate", "ForcePlanFreezeDuringExecution", "CustomFulfillmentScope") if m30.get(k)}}); print("M45", r, "base", m30.get("CustomBaseExecutionDate"))
    if m45: print("DEP_M45", dep(m45, final["Id"], "45 Days Overdue after Final notice"))
    dec, r = make("Collections decision", {"Name": "Collections decision", "StepDefinitionGroupId": LOWMED, "StepType": "ManualTask", "Scope": m30["Scope"], "UsageType": m30["UsageType"], "AssignedToId": Q["Collections - Standard"], "TaskAllocationType": "LeastLoaded", "Description": "Specialist chooses: extend, suspend billing, write off, or external agency."}); print("DECISION", r)
    if dec and m45: print("DEP_DEC", dep(dec, m45, "Collections decision after 45 Days Overdue"))
    elif dec: print("DEP_DEC_FALLBACK", dep(dec, final["Id"], "Collections decision after Final notice"))
print("NOW", json.dumps([f"{'LowMed' if s['StepDefinitionGroupId'] == LOWMED else 'High'} | {s['Name']} | {s['StepType']} | {s.get('DelayOf')} | {s.get('FlowDefinitionName')} | {s.get('CustomConfigParameter')}" for s in q(f"SELECT {F} FROM FulfillmentStepDefinition WHERE StepDefinitionGroupId IN ('{LOWMED}','{HIGH}') ORDER BY StepDefinitionGroupId, DelayOf")]))
