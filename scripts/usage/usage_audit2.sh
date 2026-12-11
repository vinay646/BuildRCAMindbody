#!/usr/bin/env bash
q() { sf data query --query "$1" --target-org target --json 2>/dev/null | jq -c '[.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] // .message'; }
qe() { sf data query --query "$1" --target-org target --json 2>&1 | jq -c 'if .result then [.result.records[]? | del(.attributes) | walk(if type=="object" then del(.attributes) else . end)] else .message end'; }
clean() { jq -c "[.[] | with_entries(select(.value != null and (.key|test(\"System|LastViewed|LastReferenced|IsDeleted|OwnerId|CreatedById|LastModifiedById|CreatedDate|LastModifiedDate\")|not)))]"; }
P="('MB-SMS','MB-PAY','MB-MKT')"
echo "5 PURP $(qe "SELECT ProductUsageResource.Product.ProductCode, ProductUsageResource.UsageResource.Code, ProductSellingModel.Name, UsageAggregationPolicy.Name, RatingFrequencyPolicy.Name, UsageOveragePolicy.Name FROM ProductUsageResourcePolicy WHERE ProductUsageResource.Product.ProductCode IN $P" | jq -c 'if type=="array" then [.[] | [.ProductUsageResource.Product.ProductCode, .ProductUsageResource.UsageResource.Code, .ProductSellingModel.Name, .UsageAggregationPolicy.Name, .RatingFrequencyPolicy.Name, .UsageOveragePolicy.Name]] else . end')"
echo "7 BINDING POLICY $(qe "SELECT FIELDS(STANDARD) FROM UsagePrdGrantBindingPolicy LIMIT 20" | clean)"
echo "10 EXPRESSION SETS $(qe "SELECT Name, ApiName, UsageType FROM ExpressionSet" | jq -c '[.[] | [.Name, .UsageType]]')"
echo "10b RR PROCS $(q "SELECT RatingProcedureName, ContextDefinition, ContextMapping, Status, COUNT(Id) n FROM RatingRequest GROUP BY RatingProcedureName, ContextDefinition, ContextMapping, Status")"
echo "11 FLOWS $(qe "SELECT ApiName, ProcessType, TriggerType, IsActive FROM FlowDefinitionView WHERE ApiName LIKE 'runtime_industries_usage%' OR ApiName LIKE '%Orchestrat%Usage%'" | jq -c '[.[] | [.ApiName, .ProcessType, .TriggerType, .IsActive]]')"
echo "12 BS ORDER 352 $(qe "SELECT FIELDS(STANDARD) FROM BillingSchedule WHERE ReferenceEntityItemId IN (SELECT Id FROM OrderItem WHERE Order.OrderNumber='00000352') LIMIT 5" | clean)"
echo "12b BS FIELDS $(sf api request rest "/services/data/v$ORG_API/sobjects/BillingSchedule/describe" --target-org target 2>/dev/null | jq -c '[.fields[] | select(.name|test("Type|Category|Usage|Liable|Resource|Binding";"i")) | {name, values:[.picklistValues[]?.value]}]')"
echo "13 READY UBPI $(qe "SELECT FIELDS(STANDARD) FROM UsageBillingPeriodItem WHERE Status = 'ReadyForInvoicing'" | clean)"
echo "13b UBPI STATUS VALUES $(sf api request rest "/services/data/v$ORG_API/sobjects/UsageBillingPeriodItem/describe" --target-org target 2>/dev/null | jq -c '[.fields[] | select(.name=="Status") | .picklistValues[].value]')"
echo "14 INVOICES WITH USAGE $(qe "SELECT Invoice.DocumentNumber, Product.ProductCode, Quantity, ChargeAmount, Type FROM InvoiceLine WHERE Product.ProductCode IN $P ORDER BY CreatedDate DESC LIMIT 8" | head -c 1200)"
echo "15 SCHEDULERS $(qe "SELECT FIELDS(STANDARD) FROM BillingBatchScheduler LIMIT 10" | clean | head -c 1500)"
