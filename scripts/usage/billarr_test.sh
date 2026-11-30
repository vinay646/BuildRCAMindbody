#!/usr/bin/env bash
# CHANGES dev test data: Billing Arrangement split test. 60% to the order account, 40% to a second payer; set on the order's
# billing schedule group; generates the invoice and reports what was invoiced to whom.
API="/services/data/v$ORG_API"
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes)]'; }
mk() { sf data create record --sobject "$1" --values "$2" --target-org target --json 2>&1 | jq -r 'if .status==0 then .result.id else "ERR " + (.message|tostring)[0:250] end'; }
echo "BA REQUIRED $(sf sobject describe --sobject BillingAccount --target-org target --json | jq -c '[.result.fields[] | select(.createable and (.nillable|not) and (.defaultedOnCreate|not)) | [.name,.type,([.picklistValues[]?.value]|join("|"))]]')"
echo "BSG FIELDS $(sf sobject describe --sobject BillingScheduleGroup --target-org target --json | jq -c '[.result.fields[] | select(.name|test("Account|Arrangement|Status|Reference"))|.name]')"
# 1 an activated order with billing schedules still to invoice
BSG=$(q "SELECT Id, BillingAccountId, ReferenceEntityId, BillingArrangementId FROM BillingScheduleGroup WHERE Id IN (SELECT BillingScheduleGroupId FROM BillingSchedule WHERE Status != 'CompletelyBilled' AND Status != 'Canceled') ORDER BY CreatedDate DESC LIMIT 1")
echo "BSG $BSG"; GID=$(echo "$BSG" | jq -r '.[0].Id'); ACC=$(echo "$BSG" | jq -r '.[0].BillingAccountId')
echo "SCHEDULES $(q "SELECT Id, Status, TotalAmount, NextBillingDate, BillingAccountId FROM BillingSchedule WHERE BillingScheduleGroupId = '$GID'")"
PAYB=$(q "SELECT Id, Name FROM Account WHERE Id != '$ACC' AND Name LIKE 'MBPayer%' ORDER BY CreatedDate DESC LIMIT 1"); [ "$PAYB" = "[]" ] && PAYB=$(q "SELECT Id, Name FROM Account WHERE Id != '$ACC' ORDER BY CreatedDate DESC LIMIT 1")
B=$(echo "$PAYB" | jq -r '.[0].Id'); echo "PAYERS A=$ACC B=$PAYB"
# 2 billing accounts (BillingAccount object) for both payers
for a in $ACC $B; do
  x=$(q "SELECT Id FROM BillingAccount WHERE AccountId = '$a' LIMIT 1" | jq -r '.[0].Id // empty')
  [ -z "$x" ] && x=$(mk BillingAccount "Name='MB Split BA $a' AccountId=$a")
  echo "BILLING ACCOUNT $a -> $x"; eval "BA_$a=$x"
done
BAA=$(eval echo \$BA_$ACC); BAB=$(eval echo \$BA_$B)
echo "BA FIELDS $(sf sobject describe --sobject BillingAccount --target-org target --json | jq -c '[.result.fields[] | select(.name|test("BillTo|Address|Payment")) | [.name,.type,(.referenceTo|join("/"))]]')"
PT=$(q "SELECT Id FROM PaymentTerm WHERE IsActive = true LIMIT 1" | jq -r '.[0].Id // empty'); [ -z "$PT" ] && PT=$(q "SELECT Id FROM PaymentTerm LIMIT 1" | jq -r '.[0].Id // empty'); echo "PAYMENT TERM $PT"
fixba() { # $1 billing account, $2 account
  C=$(q "SELECT Id FROM Contact WHERE AccountId = '$2' LIMIT 1" | jq -r '.[0].Id // empty'); [ -z "$C" ] && C=$(mk Contact "LastName='Billing' FirstName='Split' AccountId=$2 Email=split.billing@example.com")
  CPA=$(q "SELECT Id FROM ContactPointAddress WHERE ParentId = '$2' LIMIT 1" | jq -r '.[0].Id // empty'); [ -z "$CPA" ] && CPA=$(mk ContactPointAddress "Name='Billing' ParentId=$2 AddressType=Billing Street='1 Main St' City='San Luis Obispo' State=California PostalCode=93401 Country='United States'")
  echo "FIX BA $1 contact=$C address=$CPA: $(sf data update record --sobject BillingAccount --record-id $1 --values "BillToContactId=$C PrimaryBillingAddressId=$CPA PaymentTermId=$PT" --target-org target --json 2>&1 | jq -c '{status, message}')"
}
fixba $BAA $ACC; fixba $BAB $B
# 3 arrangement 60/40, then activate
ARR=$(q "SELECT Id FROM BillingArrangement WHERE Name = 'MB Split 60-40' LIMIT 1" | jq -r '.[0].Id // empty'); [ -z "$ARR" ] && ARR=$(mk BillingArrangement "Name='MB Split 60-40' Status=Draft ShouldBillRemainderToAccount=true"); echo "ARR $ARR"
echo "LINE A $(mk BillingArrangementLine "BillingArrangementId=$ARR AccountId=$ACC BillingAccountId=$BAA BillingPercentage=60")"
echo "LINE B $(mk BillingArrangementLine "BillingArrangementId=$ARR AccountId=$B BillingAccountId=$BAB BillingPercentage=40")"
echo "ACTIVATE $(sf data update record --sobject BillingArrangement --record-id $ARR --values "Status=Active" --target-org target --json 2>&1 | jq -c '{status, message}')"
echo "ARR NOW $(q "SELECT Status, RemainderBillingPercentage, VersionNumber FROM BillingArrangement WHERE Id = '$ARR'")"
# 4 on the billing schedule group
echo "SET ON BSG $(sf data update record --sobject BillingScheduleGroup --record-id $GID --values "BillingArrangementId=$ARR" --target-org target --json 2>&1 | jq -c '{status, message}')"
# 5 invoice
BS=$(q "SELECT Id FROM BillingSchedule WHERE BillingScheduleGroupId = '$GID'" | jq -c '[.[].Id]'); d=$(date -u +%Y-%m-%d)
echo "GENERATE $(sf api request rest "$API/commerce/invoicing/invoices/collection/actions/generate" --method POST --body "{\"billingScheduleIds\":$BS,\"action\":\"Draft\",\"invoiceDate\":\"$d\",\"targetDate\":\"$d\"}" --target-org target 2>&1 | jq -c '.' | cut -c1-300)"
for _ in 1 2 3 4 5 6 7 8; do sleep 15; INV=$(q "SELECT Id, DocumentNumber, Status, BillingAccount.Name, BillingArrangementId, BillingArrangementVerNumber, TotalAmount FROM Invoice WHERE BillingArrangementId = '$ARR'"); [ "$INV" != "[]" ] && break; done
echo "INVOICES WITH ARRANGEMENT $INV"
echo "ALL TODAY $(q "SELECT DocumentNumber, BillingAccount.Name, BillingArrangementId, TotalAmount, CreatedDate FROM Invoice WHERE CreatedDate = TODAY ORDER BY CreatedDate DESC LIMIT 5")"
echo "SCHEDULES AFTER $(q "SELECT Status, TotalAmount, BillingAccountId FROM BillingSchedule WHERE BillingScheduleGroupId = '$GID'")"
echo "ERRORS $(q "SELECT Id, ErrorCode, ErrorMessage FROM InvoiceBatchRun WHERE CreatedDate = TODAY LIMIT 3" ) $(q "SELECT Id, Status, ErrorMessage FROM BillingScheduleGroup WHERE Id = '$GID'")"
