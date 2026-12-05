#!/usr/bin/env python3
"""CHANGES the org (Phase 2 dunning reference setup): Dunning email folder + 4 Lightning dunning templates, payment term on billing
profiles without one, payment retry rules on the default rule set. Idempotent: existing records are kept."""
import json, subprocess, os
API = f"/services/data/v{os.environ.get('ORG_API','62.0')}"
def rest(m, p, b=None):
    a = ["api", "request", "rest", API + p, "--method", m] + (["--body", json.dumps(b)] if b is not None else [])
    r = subprocess.run(["sf", *a, "--target-org", "target"], capture_output=True, text=True)
    try: return json.loads(r.stdout) if r.stdout.strip() else {}
    except Exception: return {"raw": r.stdout[:300] + r.stderr[:300]}
def q(s): return [{k: v for k, v in x.items() if k != "attributes"} for x in json.loads(subprocess.run(["sf", "data", "query", "--query", s, "--target-org", "target", "--json"], capture_output=True, text=True).stdout).get("result", {}).get("records", [])]
def create(o, rec):
    r = rest("POST", f"/sobjects/{o}", rec); return r.get("id") if isinstance(r, dict) and r.get("id") else f"ERROR {str(r)[:300]}"
# 1. folder
f = q("SELECT Id FROM Folder WHERE DeveloperName = 'Dunning' AND Type = 'EmailTemplate'")
fid = f[0]["Id"] if f else create("Folder", {"Name": "Dunning", "DeveloperName": "Dunning", "Type": "EmailTemplate", "AccessType": "Public"})
print("FOLDER", fid)
SIGN = "<p>Thank you,<br>{{UserName}}<br>{{UserCompany}}<br>{{UserEmail}} {{UserPhone}}</p><p style=\"font-size:11px;color:#666\">You are receiving this because you are the billing contact for this account.</p>"
PAY = "<p><b>Pay now:</b> [Pay Now link – added when Pay Now / the billing portal is enabled]</p>"
def html(intro, extra=""):
    return f"<p>Hello {{{{BillToContactName}}}},</p><p>{intro}</p>{{{{InvoiceData}}}}<p><b>Total amount due: {{{{SumOfInvoiceBalance}}}}</b></p>{extra}{PAY}<p>If you have already paid, please ignore this message. Questions about these invoices? Just reply to this email.</p>{SIGN}"
T = [("MB_Dunning_Pre_Due_Reminder", "Dunning – Pre-due reminder", "Upcoming invoices for account {{AccountNumber}}",
      html("A friendly reminder that the invoices below are due in the next few days.")),
     ("MB_Dunning_First_Overdue_Reminder", "Dunning – First overdue reminder", "Payment overdue for account {{AccountNumber}}",
      html("Our records show the invoices below are now past due. Please arrange payment at your earliest convenience.")),
     ("MB_Dunning_Second_Overdue_Reminder", "Dunning – Second overdue reminder", "Second reminder: overdue invoices for account {{AccountNumber}}",
      html("Despite our earlier reminder, the invoices below are still unpaid. Please pay now or contact us so we can help.")),
     ("MB_Dunning_Final_Notice", "Dunning – Final notice", "Final notice: overdue invoices for account {{AccountNumber}}",
      html("This is our final notice. The invoices below remain unpaid.", "<p>If payment is not received within 7 days, your account may be passed to our collections team and your services may be suspended.</p>"))]
for dev, name, subj, body in T:
    e = q(f"SELECT Id FROM EmailTemplate WHERE DeveloperName = '{dev}'")
    print("TEMPLATE", name, e[0]["Id"] if e else create("EmailTemplate", {"Name": name, "DeveloperName": dev, "FolderId": fid, "TemplateType": "custom", "UiType": "SFX",
          "TemplateStyle": "none", "RelatedEntityType": "CollectionPlan", "IsActive": True, "Subject": subj, "HtmlValue": body, "Description": "MB dunning (Phase 2)"}))
# 2. payment term on billing profiles without one
dt = q("SELECT Id FROM PaymentTerm WHERE IsDefault = true AND Status = 'Active' LIMIT 1")[0]["Id"]
for b in q("SELECT Id, Name FROM BillingAccount WHERE PaymentTermId = null"):
    print("PAYTERM", b["Name"], rest("PATCH", f"/sobjects/BillingAccount/{b['Id']}", {"PaymentTermId": dt}) or "updated")
# 3. payment retry rules on the default rule set (one per gateway error category)
rs = q("SELECT Id FROM PaymentRetryRuleSet WHERE IsDefaultRuleSet = true LIMIT 1")[0]["Id"]
have = {r["PaymentGatewayErrorCategory"] for r in q(f"SELECT PaymentGatewayErrorCategory FROM PaymentRetryRule WHERE PaymentRetryRuleSetId = '{rs}'")}
R = [("CardLimit", 3, "Days", "3", "Insufficient funds / card limit: retry every 3 days, 3 times"),
     ("PaymentProcessing", 3, "Days", "1", "Processor error: retry daily, 3 times"),
     ("GatewayConnection", 4, "Hours", "2", "Gateway connection: retry every 2 hours, 4 times"),
     ("Unknown", 2, "Days", "1", "Unknown error: retry daily, twice"),
     ("PaymentInformation", 0, "Days", "1", "Invalid payment details: no retry – customer must update the payment method"),
     ("Security", 0, "Days", "1", "Security / fraud decline: no retry"),
     ("ValidationFailure", 0, "Days", "1", "Validation failure: no retry")]
for cat, mx, unit, val, desc in R:
    if cat in have: print("RETRY", cat, "exists"); continue
    print("RETRY", cat, create("PaymentRetryRule", {"PaymentRetryRuleSetId": rs, "PaymentGatewayErrorCategory": cat, "RetryIntervalType": "Fixed", "MaximumRetryCount": mx, "IntervalUnit": unit, "IntervalValue": val, "Description": desc}))
