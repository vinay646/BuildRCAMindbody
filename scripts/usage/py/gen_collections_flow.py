#!/usr/bin/env python3
"""Generates the schedule-triggered flow MB_Collections_Create_Plans (standard objects only). Usage: gen_collections_flow.py <admin email> <out file>"""
import sys
ADMIN, OUT = sys.argv[1], sys.argv[2]
X = [0]
def pos():
    X[0] += 1; return f"<locationX>{(X[0] % 6) * 260}</locationX><locationY>{(X[0] // 6) * 180}</locationY>"
def conn(t): return f"<connector><targetReference>{t}</targetReference></connector>" if t else ""
FAULT = "<faultConnector><targetReference>Email_Admin</targetReference></faultConnector>"
def cond(left, op, right):
    if isinstance(right, bool): r = f"<booleanValue>{'true' if right else 'false'}</booleanValue>"
    elif isinstance(right, (int, float)): r = f"<numberValue>{right}</numberValue>"
    elif right.startswith('lit:'): r = f"<stringValue>{right[4:]}</stringValue>"
    elif right.startswith('$') or right[0].isupper() or right.startswith('v') or right.startswith('t') or right.startswith('f') or right.startswith('c'): r = f"<elementReference>{right}</elementReference>"
    else: r = f"<stringValue>{right}</stringValue>"
    return f"<conditions><leftValueReference>{left}</leftValueReference><operator>{op}</operator><rightValue>{r}</rightValue></conditions>"
def S(v): return f"<stringValue>{v}</stringValue>"
def E(v): return f"<elementReference>{v}</elementReference>"
def N(v): return f"<numberValue>{v}</numberValue>"
el = []
def decision(name, label, rules, default):
    rs = "".join(f"<rules><name>{name}_{n}</name><conditionLogic>{lg}</conditionLogic>{''.join(cs)}{conn(t)}<label>{n.replace('_',' ')}</label></rules>" for n, lg, cs, t in rules)
    el.append(("decisions", f"<decisions><name>{name}</name><label>{label}</label>{pos()}<defaultConnector><targetReference>{default}</targetReference></defaultConnector><defaultConnectorLabel>Default</defaultConnectorLabel>{rs}</decisions>"))
def assign(name, label, items, nxt):
    it = "".join(f"<assignmentItems><assignToReference>{a}</assignToReference><operator>{op}</operator><value>{v}</value></assignmentItems>" for a, op, v in items)
    el.append(("assignments", f"<assignments><name>{name}</name><label>{label}</label>{pos()}{it}{conn(nxt)}</assignments>"))
def loop(name, label, coll, nxt, done):
    el.append(("loops", f"<loops><name>{name}</name><label>{label}</label>{pos()}<collectionReference>{coll}</collectionReference><iterationOrder>Asc</iterationOrder><nextValueConnector><targetReference>{nxt}</targetReference></nextValueConnector><noMoreValuesConnector><targetReference>{done}</targetReference></noMoreValuesConnector></loops>"))
def lookup(name, label, obj, filters, nxt, sort=None, first=False):
    fs = "".join(f"<filters><field>{f}</field><operator>{op}</operator><value>{v}</value></filters>" for f, op, v in filters)
    so = f"<sortField>{sort}</sortField><sortOrder>Asc</sortOrder>" if sort else ""
    el.append(("recordLookups", f"<recordLookups><name>{name}</name><label>{label}</label>{pos()}<assignNullValuesIfNoRecordsFound>false</assignNullValuesIfNoRecordsFound>{conn(nxt)}{FAULT}<filterLogic>and</filterLogic>{fs}<getFirstRecordOnly>{'true' if first else 'false'}</getFirstRecordOnly><object>{obj}</object>{so}<storeOutputAutomatically>true</storeOutputAutomatically></recordLookups>"))
def create(name, label, ref, nxt):
    el.append(("recordCreates", f"<recordCreates><name>{name}</name><label>{label}</label>{pos()}{conn(nxt)}{FAULT}<inputReference>{ref}</inputReference></recordCreates>"))
def update(name, label, ref, nxt):
    el.append(("recordUpdates", f"<recordUpdates><name>{name}</name><label>{label}</label>{pos()}{conn(nxt)}{FAULT}<inputReference>{ref}</inputReference></recordUpdates>"))

# 2. invoices due within the window
lookup("Get_Invoices", "Get posted invoices due within the window", "Invoice",
       [("Status", "EqualTo", S("Posted")), ("Balance", "GreaterThan", N(0)), ("DueDate", "LessThanOrEqualTo", E("fWindowDate"))], "Any_Invoices", sort="DueDate")
decision("Any_Invoices", "Any invoices?", [("Yes", "and", [cond("Get_Invoices", "IsNull", False)], "Loop_Collect_Ids")], "End_Nothing_To_Do")
loop("Loop_Collect_Ids", "Collect account and invoice Ids", "Get_Invoices", "Add_Ids", "Get_Queue")
assign("Add_Ids", "Add account and invoice Id", [("cAccountIds", "Add", E("Loop_Collect_Ids.BillingAccountId")), ("cInvoiceIds", "Add", E("Loop_Collect_Ids.Id"))], "Loop_Collect_Ids")
lookup("Get_Queue", "Get Collections - Standard queue", "Group", [("DeveloperName", "EqualTo", S("Collections_Standard")), ("Type", "EqualTo", S("Queue"))], "Get_Open_Plans", first=True)
# 4. open plans for those accounts
lookup("Get_Open_Plans", "Get open collection plans for these accounts", "CollectionPlan", [("AccountId", "In", E("cAccountIds")), ("IsClosed", "EqualTo", "<booleanValue>false</booleanValue>")], "Loop_Open_Plans")
loop("Loop_Open_Plans", "Map account to open plan", "Get_Open_Plans", "Map_Open_Plan", "Any_Open_Plans")
assign("Map_Open_Plan", "Add to account-plan map", [("tPlanMap", "Add", E("fMapEntryOpen")), ("cOpenPlanIds", "Add", E("Loop_Open_Plans.Id"))], "Loop_Open_Plans")
decision("Any_Open_Plans", "Any open plans?", [("Yes", "and", [cond("cOpenPlanIds", "IsEmpty", False)], "Get_Open_Items")], "Get_Open_Tasks")
# 3. invoices already on an open plan
lookup("Get_Open_Items", "Get items of these invoices on open plans", "CollectionPlanItem", [("InvoiceId", "In", E("cInvoiceIds")), ("CollectionPlanId", "In", E("cOpenPlanIds"))], "Loop_Open_Items")
loop("Loop_Open_Items", "Remember invoices already on an open plan", "Get_Open_Items", "Mark_On_Plan", "Get_Open_Tasks")
assign("Mark_On_Plan", "Mark invoice as on an open plan", [("tOnPlan", "Add", E("fItemInvoiceKey"))], "Loop_Open_Items")
# 7. open contact tasks (idempotent)
lookup("Get_Open_Tasks", "Get open fix-contact tasks", "Task", [("WhatId", "In", E("cAccountIds")), ("Subject", "EqualTo", E("cTaskSubject")), ("IsClosed", "EqualTo", "<booleanValue>false</booleanValue>")], "Loop_Open_Tasks")
loop("Loop_Open_Tasks", "Remember accounts with an open task", "Get_Open_Tasks", "Mark_Task", "Loop_Pass1")
assign("Mark_Task", "Mark account as having a task", [("tTaskAcc", "Add", E("Loop_Open_Tasks.WhatId"))], "Loop_Open_Tasks")
# pass 1: new plans or tasks (one per account, earliest due date first)
loop("Loop_Pass1", "Pass 1 – plans and tasks", "Get_Invoices", "P1_Already_On_Plan", "Any_New_Plans")
decision("P1_Already_On_Plan", "Invoice already on an open plan?", [("Yes", "and", [cond("tOnPlan", "Contains", "Loop_Pass1.Id")], "Loop_Pass1")], "P1_Account_Has_Plan")
decision("P1_Account_Has_Plan", "Account already has an open or new plan?", [("Yes", "or", [cond("tPlanMap", "Contains", "Loop_Pass1.BillingAccountId"), cond("tNewAcc", "Contains", "Loop_Pass1.BillingAccountId")], "Loop_Pass1")], "P1_Has_Contact")
decision("P1_Has_Contact", "Billing contact on the invoice?", [("No_Contact", "and", [cond("Loop_Pass1.BillToContactId", "IsNull", True)], "P1_Task_Exists")], "Build_Plan")
decision("P1_Task_Exists", "Task already open or queued?", [("Yes", "and", [cond("tTaskAcc", "Contains", "Loop_Pass1.BillingAccountId")], "Loop_Pass1")], "Build_Task")
assign("Build_Task", "Build fix-contact task", [("vTask.Subject", "Assign", E("cTaskSubject")), ("vTask.WhatId", "Assign", E("Loop_Pass1.BillingAccountId")), ("vTask.OwnerId", "Assign", E("Get_Queue.Id")),
       ("vTask.ActivityDate", "Assign", E("$Flow.CurrentDate")), ("vTask.Priority", "Assign", S("High")), ("vTask.Status", "Assign", S("Not Started")),
       ("vTask.Description", "Assign", E("fTaskDescription")), ("cTasks", "Add", E("vTask")), ("tTaskAcc", "Add", E("Loop_Pass1.BillingAccountId"))], "Loop_Pass1")
assign("Build_Plan", "Build collection plan", [("vPlan.AccountId", "Assign", E("Loop_Pass1.BillingAccountId")), ("vPlan.ContactId", "Assign", E("Loop_Pass1.BillToContactId")),
       ("vPlan.Duedate", "Assign", E("Loop_Pass1.DueDate")), ("vPlan.UsageType", "Assign", S("Billing")), ("cNewPlans", "Add", E("vPlan")), ("tNewAcc", "Add", E("Loop_Pass1.BillingAccountId"))], "Loop_Pass1")
decision("Any_New_Plans", "Any new plans?", [("Yes", "and", [cond("cNewPlans", "IsEmpty", False)], "Create_Plans")], "Any_Tasks")
create("Create_Plans", "Create collection plans", "cNewPlans", "Loop_New_Plans")
loop("Loop_New_Plans", "Map account to new plan", "cNewPlans", "Map_New_Plan", "Any_Tasks")
assign("Map_New_Plan", "Add new plan to map", [("tPlanMap", "Add", E("fMapEntryNew"))], "Loop_New_Plans")
decision("Any_Tasks", "Any tasks?", [("Yes", "and", [cond("cTasks", "IsEmpty", False)], "Create_Tasks")], "Loop_Pass2")
create("Create_Tasks", "Create fix-contact tasks", "cTasks", "Loop_Pass2")
# 6. pass 2: one item per invoice
loop("Loop_Pass2", "Pass 2 – collection plan items", "Get_Invoices", "P2_Already_On_Plan", "Any_Items")
decision("P2_Already_On_Plan", "Invoice already on an open plan?", [("Yes", "and", [cond("tOnPlan", "Contains", "Loop_Pass2.Id")], "Loop_Pass2")], "P2_Plan_Known")
decision("P2_Plan_Known", "Plan for the account?", [("Yes", "and", [cond("tPlanMap", "Contains", "Loop_Pass2.BillingAccountId")], "Build_Item")], "Loop_Pass2")
assign("Build_Item", "Build collection plan item", [("vItem.CollectionPlanId", "Assign", E("fPlanIdForInvoice")), ("vItem.InvoiceId", "Assign", E("Loop_Pass2.Id")), ("cItems", "Add", E("vItem")), ("tOnPlan", "Add", E("fPass2InvoiceKey"))], "Loop_Pass2")
decision("Any_Items", "Any items?", [("Yes", "and", [cond("cItems", "IsEmpty", False)], "Create_Items")], "Get_Plans_For_Risk")
create("Create_Items", "Create collection plan items", "cItems", "Get_Plans_For_Risk")
# 5. risk profile from overdue balance and aging
lookup("Get_Plans_For_Risk", "Get open plans to set risk", "CollectionPlan", [("AccountId", "In", E("cAccountIds")), ("IsClosed", "EqualTo", "<booleanValue>false</booleanValue>")], "Loop_Risk_Plans")
loop("Loop_Risk_Plans", "Each open plan", "Get_Plans_For_Risk", "Is_Strategic", "Any_Risk_Updates")
decision("Is_Strategic", "Strategic plan (set by a person)?", [("Yes", "or", [cond("Loop_Risk_Plans.OverdueRiskIndicator", "EqualTo", "lit:Strategic"), cond("Loop_Risk_Plans.CollectionPlanSegment", "EqualTo", "lit:Strategic")], "Keep_Strategic")], "Reset_Totals")
assign("Keep_Strategic", "Keep Strategic risk unchanged", [("cPlansToUpdate", "Add", E("Loop_Risk_Plans"))], "Loop_Risk_Plans")
assign("Reset_Totals", "Reset totals", [("vOverdue", "Assign", N(0)), ("vMaxDays", "Assign", N(0))], "Loop_Risk_Invoices")
loop("Loop_Risk_Invoices", "Each invoice", "Get_Invoices", "Same_Account", "Risk_Level")
decision("Same_Account", "Invoice of this account and overdue?", [("Yes", "and", [cond("Loop_Risk_Invoices.BillingAccountId", "EqualTo", "Loop_Risk_Plans.AccountId"), cond("Loop_Risk_Invoices.DaysInvoiceOverdue", "GreaterThan", 0)], "Add_Overdue")], "Loop_Risk_Invoices")
assign("Add_Overdue", "Add overdue balance", [("vOverdue", "Add", E("Loop_Risk_Invoices.Balance"))], "Older_Than_Max")
decision("Older_Than_Max", "Oldest so far?", [("Yes", "and", [cond("Loop_Risk_Invoices.DaysInvoiceOverdue", "GreaterThan", "vMaxDays")], "Set_Max_Days")], "Loop_Risk_Invoices")
assign("Set_Max_Days", "Set oldest days overdue", [("vMaxDays", "Assign", E("Loop_Risk_Invoices.DaysInvoiceOverdue"))], "Loop_Risk_Invoices")
decision("Risk_Level", "Risk profile (thresholds kept here)", [
    ("High", "or", [cond("vOverdue", "GreaterThanOrEqualTo", 5000), cond("vMaxDays", "GreaterThan", 60)], "Set_High"),
    ("Medium", "or", [cond("vOverdue", "GreaterThanOrEqualTo", 1000), cond("vMaxDays", "GreaterThan", 30)], "Set_Medium")], "Set_Low")
for lvl in ("High", "Medium", "Low"):
    assign(f"Set_{lvl}", f"Risk {lvl}", [("Loop_Risk_Plans.OverdueRiskIndicator", "Assign", S(lvl)), ("cPlansToUpdate", "Add", E("Loop_Risk_Plans"))], "Loop_Risk_Plans")
decision("Any_Risk_Updates", "Any plans to update?", [("Yes", "and", [cond("cPlansToUpdate", "IsEmpty", False)], "Update_Risk")], "End_Done")
update("Update_Risk", "Update risk profile on plans", "cPlansToUpdate", "P5_Loop_Plan_Ids")
# ===== Phase 5: start dunning orchestration once per plan (Orchestrate Transaction, Billing)
loop("P5_Loop_Plan_Ids", "Phase 5 – collect open plan Ids", "cPlansToUpdate", "P5_Add_Plan_Id", "P5_Get_Orchestrations")
assign("P5_Add_Plan_Id", "Add plan Id", [("cPlanIds", "Add", E("P5_Loop_Plan_Ids.Id"))], "P5_Loop_Plan_Ids")
lookup("P5_Get_Orchestrations", "Get existing Billing orchestration plans", "FulfillmentPlan", [("UsageType", "EqualTo", S("Billing")), ("SourceIdentifier", "In", E("cPlanIds"))], "P5_Loop_Orchestrations")
loop("P5_Loop_Orchestrations", "Remember plans already orchestrated", "P5_Get_Orchestrations", "P5_Mark_Orchestrated", "P5_Get_Fallout_Tasks")
assign("P5_Mark_Orchestrated", "Mark plan as orchestrated", [("tOrchestrated", "Add", E("fOrchKey"))], "P5_Loop_Orchestrations")
lookup("P5_Get_Fallout_Tasks", "Get open fallout tasks for these plans", "Task", [("WhatId", "In", E("cPlanIds")), ("Subject", "EqualTo", E("cFalloutSubject")), ("IsClosed", "EqualTo", "<booleanValue>false</booleanValue>")], "P5_Loop_Fallout_Tasks")
loop("P5_Loop_Fallout_Tasks", "Remember plans with an open fallout task", "P5_Get_Fallout_Tasks", "P5_Mark_Fallout", "P5_Get_Fallout_Queue")
assign("P5_Mark_Fallout", "Mark plan as having a fallout task", [("tFalloutOpen", "Add", E("P5_Loop_Fallout_Tasks.WhatId"))], "P5_Loop_Fallout_Tasks")
lookup("P5_Get_Fallout_Queue", "Get DRO Fallout queue", "Group", [("DeveloperName", "EqualTo", S("DRO_Fallout")), ("Type", "EqualTo", S("Queue"))], "P5_Loop_Start", first=True)
loop("P5_Loop_Start", "Each open plan", "cPlansToUpdate", "P5_Already_Started", "P5_Any_Fallout")
decision("P5_Already_Started", "Orchestration already started for this plan?", [("Yes", "and", [cond("tOrchestrated", "Contains", "fStartKey")], "P5_Loop_Start")], "P5_Ready")
decision("P5_Ready", "Due date, contact and risk profile filled?", [("Yes", "and", [cond("P5_Loop_Start.Duedate", "IsNull", False), cond("P5_Loop_Start.ContactId", "IsNull", False), cond("P5_Loop_Start.OverdueRiskIndicator", "IsNull", False)], "P5_Start_Orchestration")], "P5_Loop_Start")
el.append(("actionCalls", f"<actionCalls><name>P5_Start_Orchestration</name><label>Start dunning orchestration (Orchestrate Transaction)</label>{pos()}<actionName>orchestrateTransaction</actionName><actionType>orchestrateTransaction</actionType>"
           f"<connector><targetReference>P5_Submit_Failed</targetReference></connector><faultConnector><targetReference>P5_Fallout_From_Fault</targetReference></faultConnector><flowTransactionModel>CurrentTransaction</flowTransactionModel>"
           f"<inputParameters><name>transactionId</name><value>{E('P5_Loop_Start.Id')}</value></inputParameters><inputParameters><name>orchestrationType</name><value>{S('Billing')}</value></inputParameters>"
           f"<nameSegment>orchestrateTransaction</nameSegment><storeOutputAutomatically>true</storeOutputAutomatically></actionCalls>"))
decision("P5_Submit_Failed", "Submit failed?", [("Yes", "or", [cond("P5_Start_Orchestration.errorCode", "IsNull", False), cond("P5_Start_Orchestration.submitStatus", "EqualTo", "lit:Error"), cond("P5_Start_Orchestration.submitStatus", "EqualTo", "lit:Failed")], "P5_Fallout_Open")], "P5_Loop_Start")
assign("P5_Fallout_From_Fault", "Keep the fault message", [("tFailure", "Assign", E("$Flow.FaultMessage"))], "P5_Fallout_Open")
decision("P5_Fallout_Open", "Fallout task already open for this plan?", [("Yes", "and", [cond("tFalloutOpen", "Contains", "P5_Loop_Start.Id")], "P5_Loop_Start")], "P5_Build_Fallout_Task")
assign("P5_Build_Fallout_Task", "Build DRO Fallout task", [("vFallout.Subject", "Assign", E("cFalloutSubject")), ("vFallout.WhatId", "Assign", E("P5_Loop_Start.Id")), ("vFallout.OwnerId", "Assign", E("P5_Get_Fallout_Queue.Id")),
       ("vFallout.ActivityDate", "Assign", E("$Flow.CurrentDate")), ("vFallout.Priority", "Assign", S("High")), ("vFallout.Status", "Assign", S("Not Started")), ("vFallout.Description", "Assign", E("fFalloutDescription")),
       ("cFalloutTasks", "Add", E("vFallout")), ("tFalloutOpen", "Add", E("P5_Loop_Start.Id")), ("tFailure", "Assign", S(""))], "P5_Loop_Start")
decision("P5_Any_Fallout", "Any fallout tasks?", [("Yes", "and", [cond("cFalloutTasks", "IsEmpty", False)], "P5_Create_Fallout_Tasks")], "End_Done")
create("P5_Create_Fallout_Tasks", "Create DRO Fallout tasks", "cFalloutTasks", "End_Done")
assign("End_Done", "Done (phase 5 orchestration picks up open plans)", [("vDone", "Assign", "<booleanValue>true</booleanValue>")], None)
assign("End_Nothing_To_Do", "Nothing to do", [("vDone", "Assign", "<booleanValue>true</booleanValue>")], None)
el.append(("actionCalls", f"<actionCalls><name>Email_Admin</name><label>Email the admin about the failure</label>{pos()}<actionName>emailSimple</actionName><actionType>emailSimple</actionType>"
           f"<inputParameters><name>emailAddresses</name><value>{S(ADMIN)}</value></inputParameters><inputParameters><name>emailSubject</name><value>{S('MB Collections flow failed')}</value></inputParameters>"
           f"<inputParameters><name>emailBody</name><value>{E('$Flow.FaultMessage')}</value></inputParameters></actionCalls>"))

def var(n, t, coll=False, obj=None):
    return f"<variables><name>{n}</name><dataType>{t}</dataType><isCollection>{'true' if coll else 'false'}</isCollection><isInput>false</isInput><isOutput>false</isOutput>{f'<objectType>{obj}</objectType>' if obj else ''}{'<scale>2</scale>' if t=='Number' else ''}</variables>"
vars_ = [var("cAccountIds", "String", True), var("cInvoiceIds", "String", True), var("cOpenPlanIds", "String", True), var("tPlanMap", "String"), var("tOnPlan", "String"),
         var("tTaskAcc", "String"), var("tNewAcc", "String"), var("vTask", "SObject", obj="Task"), var("cTasks", "SObject", True, "Task"), var("vPlan", "SObject", obj="CollectionPlan"),
         var("cNewPlans", "SObject", True, "CollectionPlan"), var("vItem", "SObject", obj="CollectionPlanItem"), var("cItems", "SObject", True, "CollectionPlanItem"),
         var("cPlansToUpdate", "SObject", True, "CollectionPlan"), var("cPlanIds", "String", True), var("tOrchestrated", "String"), var("tFalloutOpen", "String"), var("tFailure", "String"),
         var("vFallout", "SObject", obj="Task"), var("cFalloutTasks", "SObject", True, "Task"), var("vOverdue", "Number"), var("vMaxDays", "Number"), var("vDone", "Boolean")]
consts = ("<constants><name>cTaskSubject</name><dataType>String</dataType><value><stringValue>Collections: add the billing contact</stringValue></value></constants>"
          "<constants><name>cFalloutSubject</name><dataType>String</dataType><value><stringValue>Dunning orchestration did not start</stringValue></value></constants>"
          "<constants><name>cWindowDays</name><dataType>Number</dataType><value><numberValue>5.0</numberValue></value></constants>")
def formula(n, t, expr): return f"<formulas><name>{n}</name><dataType>{t}</dataType><expression>{expr}</expression></formulas>"
forms = [formula("fWindowDate", "Date", "{!$Flow.CurrentDate} + {!cWindowDays}"),
         formula("fMapEntryOpen", "String", "&quot;;&quot; &amp; {!Loop_Open_Plans.AccountId} &amp; &quot;=&quot; &amp; {!Loop_Open_Plans.Id}"),
         formula("fMapEntryNew", "String", "&quot;;&quot; &amp; {!Loop_New_Plans.AccountId} &amp; &quot;=&quot; &amp; {!Loop_New_Plans.Id}"),
         formula("fItemInvoiceKey", "String", "&quot;;&quot; &amp; {!Loop_Open_Items.InvoiceId}"),
         formula("fPass2InvoiceKey", "String", "&quot;;&quot; &amp; {!Loop_Pass2.Id}"),
         formula("fPlanIdForInvoice", "String", "MID({!tPlanMap}, FIND(&quot;;&quot; &amp; {!Loop_Pass2.BillingAccountId} &amp; &quot;=&quot;, {!tPlanMap}) + LEN({!Loop_Pass2.BillingAccountId}) + 2, 18)"),
         formula("fOrchKey", "String", "&quot;;&quot; &amp; LEFT({!P5_Loop_Orchestrations.SourceIdentifier}, 15)"),
         formula("fStartKey", "String", "&quot;;&quot; &amp; LEFT({!P5_Loop_Start.Id}, 15)"),
         formula("fFalloutDescription", "String", "&quot;Orchestrate Transaction (Billing) failed for this collection plan. Status: &quot; &amp; {!P5_Start_Orchestration.submitStatus} &amp; &quot; Error code: &quot; &amp; {!P5_Start_Orchestration.errorCode} &amp; &quot; &quot; &amp; {!tFailure} &amp; &quot; The next daily run retries automatically.&quot;"),
         formula("fTaskDescription", "String", "&quot;Invoice &quot; &amp; {!Loop_Pass1.InvoiceNumber} &amp; &quot; is due or overdue but has no billing contact, so no collection plan was created. Add the bill-to contact; the next daily run creates the plan.&quot;")]
order = ["actionCalls", "assignments", "constants", "decisions", "formulas", "loops", "recordCreates", "recordLookups", "recordUpdates"]
body = {k: "".join(x for t, x in el if t == k) for k in order}
body["constants"] = consts; body["formulas"] = "".join(forms)
xml = ('<?xml version="1.0" encoding="UTF-8"?><Flow xmlns="http://soap.sforce.com/2006/04/metadata"><apiVersion>62.0</apiVersion>'
       + body["actionCalls"] + body["assignments"] + body["constants"] + body["decisions"]
       + "<description>Daily, after the invoice and payment batch runs: posted invoices with a balance due within 5 days get a collection plan item on the account's single open collection plan (created when missing, with due date, billing contact and risk profile). No billing contact: a task in Collections - Standard instead. Idempotent; record changes outside loops; faults email the admin. Phase 5: each open plan with due date, contact and risk profile gets one Billing orchestration (Orchestrate Transaction); failures create a DRO Fallout task and retry next day.</description>"
       + "<environments>Default</environments>" + body["formulas"]
       + "<interviewLabel>MB Collections Create Plans {!$Flow.CurrentDateTime}</interviewLabel><label>MB Collections - Create Plans</label>" + body["loops"]
       + "<processMetadataValues><name>BuilderType</name><value><stringValue>LightningFlowBuilder</stringValue></value></processMetadataValues><processMetadataValues><name>CanvasMode</name><value><stringValue>FREE_FORM_CANVAS</stringValue></value></processMetadataValues>"
       + "<processType>AutoLaunchedFlow</processType>" + body["recordCreates"] + body["recordLookups"] + body["recordUpdates"]
       + "<start><locationX>0</locationX><locationY>0</locationY><connector><targetReference>Get_Invoices</targetReference></connector><schedule><frequency>Daily</frequency><startDate>2026-12-06</startDate><startTime>05:00:00.000Z</startTime></schedule><triggerType>Scheduled</triggerType></start>"
       + "<status>Active</status>" + "".join(vars_) + "</Flow>")
open(OUT, "w").write(xml); print("written", len(el), "elements")
