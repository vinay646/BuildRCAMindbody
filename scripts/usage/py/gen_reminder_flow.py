#!/usr/bin/env python3
"""Generates MB_Dunning_Send_Reminder: DRO auto task flow (Phase 4.4). Stops without sending when the plan owes nothing / is closed,
an item has an active payment promise, or a plan invoice has an unresolved dispute; otherwise calls Send Dunning Email with the
step's template (CustomConfigParameter) or the TemplateName input; faults when the email is not sent so DRO retries / falls out."""
import sys
OUT = sys.argv[1]; X = [0]; el = []
def pos(): X[0] += 1; return f"<locationX>{(X[0] % 5) * 260}</locationX><locationY>{(X[0] // 5) * 180}</locationY>"
def conn(t): return f"<connector><targetReference>{t}</targetReference></connector>" if t else ""
def S(v): return f"<stringValue>{v}</stringValue>"
def E(v): return f"<elementReference>{v}</elementReference>"
def B(v): return f"<booleanValue>{'true' if v else 'false'}</booleanValue>"
def cond(l, op, r): return f"<conditions><leftValueReference>{l}</leftValueReference><operator>{op}</operator><rightValue>{r}</rightValue></conditions>"
def decision(n, label, rules, default):
    rs = "".join(f"<rules><name>{n}_{rn}</name><conditionLogic>{lg}</conditionLogic>{''.join(cs)}{conn(t)}<label>{rn.replace('_',' ')}</label></rules>" for rn, lg, cs, t in rules)
    el.append(("decisions", f"<decisions><name>{n}</name><label>{label}</label>{pos()}<defaultConnector><targetReference>{default}</targetReference></defaultConnector><defaultConnectorLabel>Default</defaultConnectorLabel>{rs}</decisions>"))
def assign(n, label, items, nxt):
    it = "".join(f"<assignmentItems><assignToReference>{a}</assignToReference><operator>{op}</operator><value>{v}</value></assignmentItems>" for a, op, v in items)
    el.append(("assignments", f"<assignments><name>{n}</name><label>{label}</label>{pos()}{it}{conn(nxt)}</assignments>"))
def lookup(n, label, obj, filters, nxt, first=True, logic="and"):
    fs = "".join(f"<filters><field>{f}</field><operator>{op}</operator><value>{v}</value></filters>" for f, op, v in filters)
    el.append(("recordLookups", f"<recordLookups><name>{n}</name><label>{label}</label>{pos()}<assignNullValuesIfNoRecordsFound>false</assignNullValuesIfNoRecordsFound>{conn(nxt)}<filterLogic>{logic}</filterLogic>{fs}<getFirstRecordOnly>{'true' if first else 'false'}</getFirstRecordOnly><object>{obj}</object><storeOutputAutomatically>true</storeOutputAutomatically></recordLookups>"))
def loop(n, label, coll, nxt, done):
    el.append(("loops", f"<loops><name>{n}</name><label>{label}</label>{pos()}<collectionReference>{coll}</collectionReference><iterationOrder>Asc</iterationOrder><nextValueConnector><targetReference>{nxt}</targetReference></nextValueConnector><noMoreValuesConnector><targetReference>{done}</targetReference></noMoreValuesConnector></loops>"))

lookup("Get_Step", "Get the orchestration step", "FulfillmentStep", [("Id", "EqualTo", E("fAnyId"))], "Get_Orchestration_Plan")
lookup("Get_Orchestration_Plan", "Get the orchestration plan", "FulfillmentPlan", [("Id", "EqualTo", E("fOrchPlanId"))], "Get_Collection_Plan")
lookup("Get_Collection_Plan", "Get the collection plan", "CollectionPlan", [("Id", "EqualTo", E("fCollectionPlanId"))], "Plan_Found")
decision("Plan_Found", "Collection plan found?", [("No", "and", [cond("Get_Collection_Plan", "IsNull", B(True))], "Result_No_Plan")], "Get_Step_Definition")
lookup("Get_Step_Definition", "Get the step definition", "FulfillmentStepDefinition", [("Id", "EqualTo", E("Get_Step.FulfillmentStepDefinitionId"))], "Get_Step_Group")
lookup("Get_Step_Group", "Get the step's risk group", "FulfillmentStepDefinitionGroup", [("Id", "EqualTo", E("Get_Step_Definition.StepDefinitionGroupId"))], "Risk_Group_Matches")
decision("Risk_Group_Matches", "Step's risk group matches the plan's risk?", [("No", "and", [cond("fWrongRiskGroup", "EqualTo", B(True))], "Result_Other_Group")], "Nothing_Owed")
decision("Nothing_Owed", "Plan closed or nothing owed?", [("Yes", "or", [cond("Get_Collection_Plan.IsClosed", "EqualTo", B(True)), cond("Get_Collection_Plan.TotalInvoiceBalance", "LessThanOrEqualTo", "<numberValue>0</numberValue>")], "Result_Nothing_Owed")], "Get_Items")
lookup("Get_Items", "Get the plan's items", "CollectionPlanItem", [("CollectionPlanId", "EqualTo", E("Get_Collection_Plan.Id"))], "Loop_Items", first=False)
loop("Loop_Items", "Collect item and invoice Ids", "Get_Items", "Add_Ids", "Any_Items")
assign("Add_Ids", "Add Ids", [("cItemIds", "Add", E("Loop_Items.Id")), ("cInvoiceIds", "Add", E("Loop_Items.InvoiceId"))], "Loop_Items")
decision("Any_Items", "Any items?", [("Yes", "and", [cond("cItemIds", "IsEmpty", B(False))], "Get_Promises")], "Send_Or_Dry_Run")
lookup("Get_Promises", "Get active payment promises", "PaymentSchedule", [("Type", "EqualTo", S("PromiseToPay")), ("CollectionPlanItemId", "In", E("cItemIds")), ("Status", "EqualTo", S("Open")), ("Status", "EqualTo", S("Accepted"))], "Promise_Active", logic="1 AND 2 AND (3 OR 4)")
decision("Promise_Active", "Active payment promise?", [("Yes", "and", [cond("Get_Promises", "IsNull", B(False))], "Result_Promise")], "Get_Disputes")
lookup("Get_Disputes", "Get unresolved disputes on plan invoices", "Dispute", [("InvoiceId", "In", E("cInvoiceIds")), ("ResolutionAction", "IsNull", B(True))], "Dispute_Open")
decision("Dispute_Open", "Unresolved dispute?", [("Yes", "and", [cond("Get_Disputes", "IsNull", B(False))], "Result_Dispute")], "Send_Or_Dry_Run")
decision("Send_Or_Dry_Run", "Dry run?", [("Yes", "and", [cond("DryRun", "EqualTo", B(True))], "Result_Would_Send")], "Send_Dunning_Email")
el.append(("actionCalls", f"<actionCalls><name>Send_Dunning_Email</name><label>Send Dunning Email</label>{pos()}<actionName>blngSendDunningEmail</actionName><actionType>blngSendDunningEmail</actionType>{conn('Email_Sent')}<flowTransactionModel>CurrentTransaction</flowTransactionModel>"
           f"<inputParameters><name>collectionPlanId</name><value>{E('Get_Collection_Plan.Id')}</value></inputParameters><inputParameters><name>emailTemplateNameOrId</name><value>{E('fTemplate')}</value></inputParameters>"
           f"<nameSegment>blngSendDunningEmail</nameSegment><storeOutputAutomatically>true</storeOutputAutomatically></actionCalls>"))
decision("Email_Sent", "Email sent?", [("Yes", "and", [cond("Send_Dunning_Email.isDunningEmailSent", "EqualTo", B(True))], "Result_Sent")], "Result_Not_Sent")
for n, txt, nxt in [("Result_No_Plan", "Failed: no collection plan found for this step (check the step input)", "Raise_Failure"), ("Result_Other_Group", "Stopped: step belongs to the other risk group", None), ("Result_Nothing_Owed", "Stopped: plan closed or nothing owed", None),
                    ("Result_Promise", "Stopped: active payment promise", None), ("Result_Dispute", "Stopped: unresolved billing dispute", None),
                    ("Result_Would_Send", "Dry run: would send", None), ("Result_Sent", "Sent", None)]:
    assign(n, txt, [("Result", "Assign", S(txt))], nxt)
assign("Result_Not_Sent", "Email not sent", [("Result", "Assign", E("fNotSent"))], "Raise_Failure")
# deliberate fault so DRO retries / routes to fallout: create an item without its required plan
el.append(("recordCreates", f"<recordCreates><name>Raise_Failure</name><label>Raise failure (shows the reason)</label>{pos()}<inputAssignments><field>Subject</field><value>{E('Result')}</value></inputAssignments><inputAssignments><field>WhatId</field><value>{E('fDiag')}</value></inputAssignments><object>Task</object></recordCreates>"))

def var(n, t, coll=False, inp=False, out=False, obj=None, default=None):
    d = f"<value>{default}</value>" if default else ""
    return f"<variables><name>{n}</name><dataType>{t}</dataType><isCollection>{'true' if coll else 'false'}</isCollection><isInput>{'true' if inp else 'false'}</isInput><isOutput>{'true' if out else 'false'}</isOutput>{f'<objectType>{obj}</objectType>' if obj else ''}{d}</variables>"
vars_ = [var("FulfillmentStepId", "String", inp=True), var("StepId", "String", inp=True), var("recordId", "String", inp=True), var("FulfillmentPlanId", "String", inp=True), var("CollectionPlanId", "String", inp=True), var("TemplateName", "String", inp=True), var("DryRun", "Boolean", inp=True, default=B(False)),
         var("Result", "String", out=True), var("cItemIds", "String", True), var("cInvoiceIds", "String", True)]
forms = ("<formulas><name>fAnyId</name><dataType>String</dataType><expression>BLANKVALUE({!FulfillmentStepId}, BLANKVALUE({!StepId}, BLANKVALUE({!recordId}, BLANKVALUE({!FulfillmentPlanId}, {!CollectionPlanId}))))</expression></formulas>"
         "<formulas><name>fOrchPlanId</name><dataType>String</dataType><expression>IF(NOT(ISBLANK({!Get_Step.FulfillmentPlanId})), {!Get_Step.FulfillmentPlanId}, {!fAnyId})</expression></formulas>"
         "<formulas><name>fCollectionPlanId</name><dataType>String</dataType><expression>IF(NOT(ISBLANK({!Get_Orchestration_Plan.SourceIdentifier})), {!Get_Orchestration_Plan.SourceIdentifier}, {!fAnyId})</expression></formulas>"
         "<formulas><name>fDiag</name><dataType>String</dataType><expression>&quot;DUNNING_DIAG step=&quot; &amp; {!FulfillmentStepId} &amp; &quot; stepId=&quot; &amp; {!StepId} &amp; &quot; recordId=&quot; &amp; {!recordId} &amp; &quot; planId=&quot; &amp; {!FulfillmentPlanId} &amp; &quot; cpId=&quot; &amp; {!CollectionPlanId} &amp; &quot; | &quot; &amp; {!Result}</expression></formulas>"
         "<formulas><name>fTemplate</name><dataType>String</dataType><expression>IF(ISBLANK({!TemplateName}), {!Get_Step.CustomConfigParameter}, {!TemplateName})</expression></formulas>"
         "<formulas><name>fWrongRiskGroup</name><dataType>Boolean</dataType><expression>AND(NOT(ISBLANK({!Get_Step_Group.Name})), CONTAINS({!Get_Step_Group.Name}, &quot;High&quot;) &lt;&gt; ISPICKVAL({!Get_Collection_Plan.OverdueRiskIndicator}, &quot;High&quot;))</expression></formulas>"
         "<formulas><name>fNotSent</name><dataType>String</dataType><expression>&quot;Dunning email not sent: &quot; &amp; {!Send_Dunning_Email.additionalInformation}</expression></formulas>")
order = ["actionCalls", "assignments", "decisions"]
xml = ('<?xml version="1.0" encoding="UTF-8"?><Flow xmlns="http://soap.sforce.com/2006/04/metadata"><apiVersion>62.0</apiVersion>'
       + "".join(x for t, x in el if t == "actionCalls") + "".join(x for t, x in el if t == "assignments") + "".join(x for t, x in el if t == "decisions")
       + "<description>Dunning auto task (Phase 4.4). Reads the collection plan from the orchestration step; stops successfully if the plan is closed or owes nothing, an item has an active payment promise (Payment Schedule, Promise to Pay, Open/Accepted), or a plan invoice has an unresolved dispute. Also stops when the step's risk group (High Risk Accounts vs Low and Medium Risk Accounts) doesn't match the plan's Overdue Risk Indicator. Otherwise sends the dunning email with the step's template (Custom Config Parameter) or the TemplateName input. Fails when the email is not sent so DRO retries and falls out. DryRun = true checks without sending.</description>"
       + "<environments>Default</environments>" + forms + "<interviewLabel>MB Dunning Send Reminder {!$Flow.CurrentDateTime}</interviewLabel><label>MB Dunning - Send Reminder</label>"
       + "".join(x for t, x in el if t == "loops")
       + "<processMetadataValues><name>BuilderType</name><value><stringValue>LightningFlowBuilder</stringValue></value></processMetadataValues><processMetadataValues><name>CanvasMode</name><value><stringValue>FREE_FORM_CANVAS</stringValue></value></processMetadataValues>"
       + "<processType>AutoLaunchedFlow</processType>" + "".join(x for t, x in el if t == "recordCreates") + "".join(x for t, x in el if t == "recordLookups")
       + "<start><locationX>0</locationX><locationY>0</locationY><connector><targetReference>Get_Step</targetReference></connector></start><status>Active</status>" + "".join(vars_) + "</Flow>")
open(OUT, "w").write(xml); print("written", len(el))
