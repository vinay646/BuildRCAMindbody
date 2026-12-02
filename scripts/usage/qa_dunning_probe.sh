#!/usr/bin/env bash
# Read-only: dunning / collections objects, fields and setup present in the org
sf sobject list --sobject all --target-org target --json | jq -r '.result[]' | grep -iE 'dunn|collect|retry|delinq|overdue|paymentschedul|writeoff|PaymentRun|Suspen' | tr '\n' ' '; echo
for o in Account Invoice BillingAccount; do echo "== $o"; sf sobject describe -s $o --target-org target --json | jq -r '.result.fields[] | select(.name|test("unn|ollect|elinq|verdue|Balance|Status|Retry|Suspend|PaymentMethod";"i")) | "\(.name) [\(.type)] \(.label)"' | tr '\n' ';'; echo; done
sf data query -q "SELECT DeveloperName, ProcessType FROM FlowDefinitionView WHERE IsActive = true AND (DeveloperName LIKE '%unn%' OR DeveloperName LIKE '%ollect%' OR DeveloperName LIKE '%verdue%' OR DeveloperName LIKE '%elinq%' OR DeveloperName LIKE '%Retry%')" --target-org target 2>&1 | tail -8
sf data query -q "SELECT Status, COUNT(Id) n, SUM(Balance) bal FROM Invoice GROUP BY Status" --target-org target 2>&1 | tail -6
sf data query -q "SELECT COUNT(Id) FROM Invoice WHERE DueDate < TODAY AND Balance > 0 AND Status = 'Posted'" --target-org target 2>&1 | tail -3
