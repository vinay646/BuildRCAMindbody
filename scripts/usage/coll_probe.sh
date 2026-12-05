#!/usr/bin/env bash
# Read-only: Collection Plan / Item / Invoice fields, picklists, queue, sample data
q() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c '[.result.records[]? | del(.attributes)] // .message'; }
for o in CollectionPlan CollectionPlanItem CollectionPlanReason Invoice; do
 echo "F $o $(sf sobject describe --sobject $o --target-org target --json 2>&1 | jq -c '[.result.fields[]? | select(.custom or (.name|test("^(Id|IsDeleted|CreatedDate|CreatedById|LastModifiedDate|LastModifiedById|SystemModstamp|LastViewedDate|LastReferencedDate|CurrencyIsoCode)$")|not)) | {n:.name,t:.type,req:((.nillable|not) and .createable and (.defaultedOnCreate|not)),c:.createable,r:(.referenceTo|join(",")),p:([.picklistValues[]?.value]|join("|"))}]')"
done
echo "QUEUE $(q "SELECT Id, Name, DeveloperName FROM Group WHERE Type = 'Queue' AND Name LIKE '%Collection%'")"
echo "QSOBJ $(q "SELECT Queue.Name, SobjectType FROM QueueSobject WHERE Queue.Name LIKE '%Collection%'")"
echo "PLANS $(q "SELECT COUNT(Id) c FROM CollectionPlan") ITEMS $(q "SELECT COUNT(Id) c FROM CollectionPlanItem")"
echo "INV $(q "SELECT Status, COUNT(Id) c, SUM(Balance) b FROM Invoice GROUP BY Status")"
echo "OVERDUE $(q "SELECT COUNT(Id) c FROM Invoice WHERE Status = 'Posted' AND Balance > 0 AND DueDate <= NEXT_N_DAYS:5")"
echo "FLOWS $(q "SELECT ApiName, IsActive, ProcessType FROM FlowDefinitionView WHERE ApiName LIKE '%Collection%' OR ApiName LIKE '%Dunning%'")"
